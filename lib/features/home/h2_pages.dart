import 'dart:async';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/api/api_failure.dart';
import '../../core/api/private_api.dart';
import '../catalogs/catalog_repository.dart';
import '../clients/client_repository.dart';
import '../products/product_repository.dart';
import 'private_list_controller.dart';

String h2Error(ApiFailure error, {bool mutation = false}) =>
    switch (error.kind) {
      ApiFailureKind.notFound => 'No se encontró el registro solicitado.',
      ApiFailureKind.conflict =>
        'El registro entra en conflicto con datos existentes o está en uso.',
      ApiFailureKind.validation ||
      ApiFailureKind.invalidRequest => 'Revisa los datos ingresados.',
      ApiFailureKind.rateLimited =>
        'Límite de solicitudes alcanzado. Espera antes de reintentar.',
      ApiFailureKind.uncertain => 'No se pudo confirmar si el cambio se aplicó. Vuelve al listado y actualízalo antes de intentar nuevamente.',
      ApiFailureKind.timeout || ApiFailureKind.network when mutation => 'No se pudo confirmar el resultado. Actualiza el listado antes de intentar de nuevo.',
      ApiFailureKind.timeout ||
      ApiFailureKind.network => 'No hay conexión. Intenta nuevamente.',
      ApiFailureKind.unauthorized ||
      ApiFailureKind.cancelled => 'La sesión ya no está disponible.',
      _ => 'No se pudo completar la operación.',
    };

String _catalogError(String name, ApiFailure error) => switch (error.kind) {
  ApiFailureKind.invalidResponse =>
    'Formato no reconocido en catálogo $name. Revisa el diagnóstico H2 antes de reintentar.',
  ApiFailureKind.network || ApiFailureKind.timeout =>
    'No hay conexión al cargar catálogo $name. Reintenta manualmente.',
  _ => 'No se pudo cargar catálogo $name. ${h2Error(error)}',
};

class _CatalogLoadFailure implements Exception {
  const _CatalogLoadFailure(this.name, this.failure);
  final String name;
  final ApiFailure failure;
}

class _RateGate {
  DateTime? until;
  Timer? timer;
  bool get blocked => until?.isAfter(DateTime.now()) ?? false;
  void record(ApiFailure failure, VoidCallback onElapsed) {
    if (failure.kind != ApiFailureKind.rateLimited) return;
    final delay =
        failure.retryAfter != null && failure.retryAfter! > Duration.zero
        ? failure.retryAfter!
        : const Duration(seconds: 60);
    until = DateTime.now().add(delay);
    timer?.cancel();
    timer = Timer(delay, onElapsed);
  }

  void dispose() => timer?.cancel();
}

class ClientsPage extends StatefulWidget {
  const ClientsPage({super.key});
  @override
  State<ClientsPage> createState() => _ClientsPageState();
}

class _ClientsPageState extends State<ClientsPage> {
  late final PrivateApi api;
  late int epoch;
  late final ClientRepository repository;
  late final PrivateListController<Client> list;
  final search = TextEditingController();
  bool actionBusy = false;
  String? actionMessage;
  final actionRate = _RateGate();

  @override
  void initState() {
    super.initState();
    api = context.read<PrivateApi>();
    epoch = api.sessionEpoch;
    api.addListener(_onSession);
    repository = ClientRepository(api);
    list = PrivateListController(
      api,
      (q, p) => repository.list(query: q, page: p),
    )..load();
  }

  @override
  void dispose() {
    api.removeListener(_onSession);
    actionRate.dispose();
    list.dispose();
    search.dispose();
    super.dispose();
  }

  void _onSession() {
    if (api.canAccessPrivateArea && api.sessionEpoch == epoch) return;
    epoch = api.sessionEpoch;
    if (mounted) {
      setState(() {
        actionBusy = false;
        actionMessage = null;
      });
    }
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) Navigator.of(context).popUntil((route) => route.isFirst);
    });
  }

  Future<void> openForm([Client? client]) async {
    if (actionBusy || actionRate.blocked || list.isBlocked) return;
    final epoch = context.read<PrivateApi>().sessionEpoch;
    final changed = await Navigator.of(context).push<bool>(
      MaterialPageRoute(
        builder: (_) => ClientFormPage(repository: repository, initial: client),
      ),
    );
    if (!mounted || context.read<PrivateApi>().sessionEpoch != epoch) {
      return;
    }
    if (changed == true) setState(() => actionMessage = 'Cliente guardado.');
    if (changed == false) {
      setState(
        () =>
            actionMessage = h2Error(const ApiFailure(ApiFailureKind.uncertain)),
      );
    }
    await list.load(query: list.query);
  }

  Future<void> edit(Client client) async {
    if (actionBusy || actionRate.blocked || list.isBlocked) return;
    final epoch = context.read<PrivateApi>().sessionEpoch;
    setState(() => actionBusy = true);
    try {
      final detail = await repository.get(client.id);
      if (!mounted) return;
      setState(() => actionBusy = false);
      if (context.read<PrivateApi>().sessionEpoch == epoch) {
        await openForm(detail);
      }
    } on ApiFailure catch (e) {
      if (mounted) {
        if (context.read<PrivateApi>().sessionEpoch == epoch) {
          actionRate.record(e, () {
            if (mounted) setState(() {});
          });
        }
        setState(() {
          actionBusy = false;
          if (context.read<PrivateApi>().sessionEpoch == epoch) {
            actionMessage = e.kind == ApiFailureKind.notFound
                ? 'El cliente ya no está disponible. Se actualizará el listado.'
                : h2Error(e);
          }
        });
        if (e.kind == ApiFailureKind.notFound && api.sessionEpoch == epoch) {
          await list.load(query: list.query);
        }
      }
    }
  }

  Future<void> delete(Client client) async {
    if (actionBusy || actionRate.blocked || list.isBlocked) return;
    final epoch = context.read<PrivateApi>().sessionEpoch;
    final confirm = await showDialog<bool>(
      context: context,
      builder: (dialog) => AlertDialog(
        title: const Text('Eliminar cliente'),
        content: Text('¿Eliminar ${client.name}?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialog, false),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialog, true),
            child: const Text('Eliminar'),
          ),
        ],
      ),
    );
    if (confirm != true ||
        !mounted ||
        actionBusy ||
        context.read<PrivateApi>().sessionEpoch != epoch) {
      return;
    }
    setState(() {
      actionBusy = true;
      actionMessage = null;
    });
    try {
      await repository.delete(client.id);
      if (!mounted || context.read<PrivateApi>().sessionEpoch != epoch) {
        return;
      }
      setState(() => actionMessage = 'Cliente eliminado.');
      await list.load(query: list.query);
    } on ApiFailure catch (e) {
      if (mounted && context.read<PrivateApi>().sessionEpoch == epoch) {
        actionRate.record(e, () {
          if (mounted) setState(() {});
        });
        setState(
          () => actionMessage = e.kind == ApiFailureKind.notFound
              ? 'El cliente ya no está disponible. Se actualizará el listado.'
              : h2Error(e, mutation: true),
        );
        if (e.kind == ApiFailureKind.notFound) {
          await list.load(query: list.query);
        }
      }
    } finally {
      if (mounted) setState(() => actionBusy = false);
    }
  }

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
    animation: list,
    builder: (context, _) => _EntityList(
      title: 'Clientes',
      search: search,
      onSearch: list.isBlocked
          ? null
          : () => list.load(query: search.text.trim()),
      onCreate: actionBusy || actionRate.blocked || list.isBlocked
          ? null
          : () => openForm(),
      onRefresh: list.isBlocked
          ? null
          : () => list.load(query: list.query, page: list.page),
      loading: list.loading || actionBusy,
      hasLoaded: list.hasLoaded,
      error: list.error == null ? null : h2Error(list.error!),
      message: actionMessage,
      empty: list.query.isEmpty
          ? 'Todavía no hay clientes.'
          : 'No se encontraron clientes.',
      items: list.items
          .map(
            (client) => Card(
              child: ListTile(
                title: Text(client.name),
                subtitle: Text(client.rnc ?? 'Sin RNC'),
                trailing: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    IconButton(
                      tooltip: 'Editar ${client.name}',
                      onPressed:
                          actionBusy || actionRate.blocked || list.isBlocked
                          ? null
                          : () => edit(client),
                      icon: const Icon(Icons.edit),
                    ),
                    IconButton(
                      tooltip: 'Eliminar ${client.name}',
                      onPressed:
                          actionBusy || actionRate.blocked || list.isBlocked
                          ? null
                          : () => delete(client),
                      icon: const Icon(Icons.delete_outline),
                    ),
                  ],
                ),
              ),
            ),
          )
          .toList(),
      page: list.page,
      hasNext: list.hasNext,
      onPrevious: list.page > 1 && !list.loading && !list.isBlocked
          ? () => list.load(query: list.query, page: list.page - 1)
          : null,
      onNext: list.hasNext && !list.loading && !list.isBlocked
          ? () => list.load(query: list.query, page: list.page + 1)
          : null,
    ),
  );
}

class ProductsPage extends StatefulWidget {
  const ProductsPage({super.key});
  @override
  State<ProductsPage> createState() => _ProductsPageState();
}

class _ProductsPageState extends State<ProductsPage> {
  late final PrivateApi api;
  late int epoch;
  late final ProductRepository repository;
  late final CatalogRepository catalogs;
  late final PrivateListController<Product> list;
  final search = TextEditingController();
  bool actionBusy = false;
  String? actionMessage;
  final actionRate = _RateGate();

  @override
  void initState() {
    super.initState();
    api = context.read<PrivateApi>();
    epoch = api.sessionEpoch;
    api.addListener(_onSession);
    repository = ProductRepository(api);
    catalogs = CatalogRepository(api);
    list = PrivateListController(
      api,
      (q, p) => repository.list(query: q, page: p),
    )..load();
  }

  @override
  void dispose() {
    api.removeListener(_onSession);
    actionRate.dispose();
    catalogs.clear();
    list.dispose();
    search.dispose();
    super.dispose();
  }

  void _onSession() {
    if (api.canAccessPrivateArea && api.sessionEpoch == epoch) return;
    epoch = api.sessionEpoch;
    if (mounted) {
      setState(() {
        actionBusy = false;
        actionMessage = null;
      });
    }
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) Navigator.of(context).popUntil((route) => route.isFirst);
    });
  }

  Future<void> openForm([Product? product]) async {
    if (actionBusy || actionRate.blocked || list.isBlocked) return;
    final epoch = context.read<PrivateApi>().sessionEpoch;
    final changed = await Navigator.of(context).push<bool>(
      MaterialPageRoute(
        builder: (_) => ProductFormPage(
          repository: repository,
          catalogs: catalogs,
          initial: product,
        ),
      ),
    );
    if (!mounted || context.read<PrivateApi>().sessionEpoch != epoch) {
      return;
    }
    if (changed == true) setState(() => actionMessage = 'Producto guardado.');
    if (changed == false) {
      setState(
        () =>
            actionMessage = h2Error(const ApiFailure(ApiFailureKind.uncertain)),
      );
    }
    await list.load(query: list.query);
  }

  Future<void> edit(Product product) async {
    if (actionBusy || actionRate.blocked || list.isBlocked) return;
    final epoch = context.read<PrivateApi>().sessionEpoch;
    setState(() => actionBusy = true);
    try {
      final detail = await repository.get(product.id);
      if (!mounted) return;
      setState(() => actionBusy = false);
      if (context.read<PrivateApi>().sessionEpoch == epoch) {
        await openForm(detail);
      }
    } on ApiFailure catch (e) {
      if (mounted) {
        if (context.read<PrivateApi>().sessionEpoch == epoch) {
          actionRate.record(e, () {
            if (mounted) setState(() {});
          });
        }
        setState(() {
          actionBusy = false;
          if (context.read<PrivateApi>().sessionEpoch == epoch) {
            actionMessage = e.kind == ApiFailureKind.notFound
                ? 'El producto ya no está disponible. Se actualizará el listado.'
                : h2Error(e);
          }
        });
        if (e.kind == ApiFailureKind.notFound && api.sessionEpoch == epoch) {
          await list.load(query: list.query);
        }
      }
    }
  }

  Future<void> delete(Product product) async {
    if (actionBusy || actionRate.blocked || list.isBlocked) return;
    final epoch = context.read<PrivateApi>().sessionEpoch;
    final confirm = await showDialog<bool>(
      context: context,
      builder: (dialog) => AlertDialog(
        title: const Text('Eliminar producto'),
        content: Text('¿Eliminar ${product.name}?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialog, false),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialog, true),
            child: const Text('Eliminar'),
          ),
        ],
      ),
    );
    if (confirm != true ||
        !mounted ||
        actionBusy ||
        context.read<PrivateApi>().sessionEpoch != epoch) {
      return;
    }
    setState(() {
      actionBusy = true;
      actionMessage = null;
    });
    try {
      await repository.delete(product.id);
      if (!mounted || context.read<PrivateApi>().sessionEpoch != epoch) {
        return;
      }
      setState(() => actionMessage = 'Producto eliminado.');
      await list.load(query: list.query);
    } on ApiFailure catch (e) {
      if (mounted && context.read<PrivateApi>().sessionEpoch == epoch) {
        actionRate.record(e, () {
          if (mounted) setState(() {});
        });
        setState(
          () => actionMessage = e.kind == ApiFailureKind.notFound
              ? 'El producto ya no está disponible. Se actualizará el listado.'
              : h2Error(e, mutation: true),
        );
        if (e.kind == ApiFailureKind.notFound) {
          await list.load(query: list.query);
        }
      }
    } finally {
      if (mounted) setState(() => actionBusy = false);
    }
  }

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
    animation: list,
    builder: (context, _) => _EntityList(
      title: 'Productos',
      search: search,
      onSearch: list.isBlocked
          ? null
          : () => list.load(query: search.text.trim()),
      onCreate: actionBusy || actionRate.blocked || list.isBlocked
          ? null
          : () => openForm(),
      onRefresh: list.isBlocked
          ? null
          : () => list.load(query: list.query, page: list.page),
      loading: list.loading || actionBusy,
      hasLoaded: list.hasLoaded,
      error: list.error == null ? null : h2Error(list.error!),
      message: actionMessage,
      empty: list.query.isEmpty
          ? 'Todavía no hay productos.'
          : 'No se encontraron productos.',
      items: list.items
          .map(
            (product) => Card(
              child: ListTile(
                title: Text(product.name),
                subtitle: Text(
                  'RD\$ ${product.price.toStringAsFixed(2)} · ITBIS ${product.taxRate?.toString() ?? '—'}% · ${product.active == false ? 'Inactivo' : 'Activo'}',
                ),
                trailing: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    IconButton(
                      tooltip: 'Editar ${product.name}',
                      onPressed:
                          actionBusy || actionRate.blocked || list.isBlocked
                          ? null
                          : () => edit(product),
                      icon: const Icon(Icons.edit),
                    ),
                    IconButton(
                      tooltip: 'Eliminar ${product.name}',
                      onPressed:
                          actionBusy || actionRate.blocked || list.isBlocked
                          ? null
                          : () => delete(product),
                      icon: const Icon(Icons.delete_outline),
                    ),
                  ],
                ),
              ),
            ),
          )
          .toList(),
      page: list.page,
      hasNext: list.hasNext,
      onPrevious: list.page > 1 && !list.loading && !list.isBlocked
          ? () => list.load(query: list.query, page: list.page - 1)
          : null,
      onNext: list.hasNext && !list.loading && !list.isBlocked
          ? () => list.load(query: list.query, page: list.page + 1)
          : null,
    ),
  );
}

class _EntityList extends StatelessWidget {
  const _EntityList({
    required this.title,
    required this.search,
    required this.onSearch,
    required this.onCreate,
    required this.onRefresh,
    required this.loading,
    required this.hasLoaded,
    required this.error,
    required this.message,
    required this.empty,
    required this.items,
    required this.page,
    required this.hasNext,
    required this.onPrevious,
    required this.onNext,
  });
  final String title, empty;
  final TextEditingController search;
  final VoidCallback? onSearch, onCreate, onRefresh, onPrevious, onNext;
  final bool loading, hasLoaded, hasNext;
  final String? error, message;
  final List<Widget> items;
  final int page;
  @override
  Widget build(BuildContext context) => Column(
    children: [
      Padding(
        padding: const EdgeInsets.all(12),
        child: Row(
          children: [
            Expanded(
              child: TextField(
                controller: search,
                decoration: InputDecoration(
                  labelText: 'Buscar $title',
                  border: const OutlineInputBorder(),
                ),
                onSubmitted: (_) => onSearch?.call(),
              ),
            ),
            IconButton(
              tooltip: 'Buscar',
              onPressed: onSearch,
              icon: const Icon(Icons.search),
            ),
            IconButton(
              tooltip: 'Actualizar',
              onPressed: onRefresh,
              icon: const Icon(Icons.refresh),
            ),
          ],
        ),
      ),
      Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16),
        child: Row(
          children: [
            Text(title, style: Theme.of(context).textTheme.titleLarge),
            const Spacer(),
            FilledButton.icon(
              onPressed: onCreate,
              icon: const Icon(Icons.add),
              label: const Text('Nuevo'),
            ),
          ],
        ),
      ),
      if (loading) const LinearProgressIndicator(),
      if (error != null)
        Padding(
          padding: const EdgeInsets.all(12),
          child: Text(error!, key: const Key('h2-list-error')),
        ),
      if (message != null)
        Padding(
          padding: const EdgeInsets.all(12),
          child: Text(message!, key: const Key('h2-action-message')),
        ),
      Expanded(
        child: items.isNotEmpty
            ? ListView(children: items)
            : loading
            ? const Center(child: CircularProgressIndicator())
            : error != null
            ? const Center(child: Text('No se pudo cargar el listado.'))
            : hasLoaded
            ? Center(child: Text(empty))
            : const SizedBox.shrink(),
      ),
      Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          IconButton(
            tooltip: 'Página anterior',
            onPressed: onPrevious,
            icon: const Icon(Icons.chevron_left),
          ),
          Text('Página $page'),
          IconButton(
            tooltip: 'Página siguiente',
            onPressed: onNext,
            icon: const Icon(Icons.chevron_right),
          ),
        ],
      ),
    ],
  );
}

class ClientFormPage extends StatefulWidget {
  const ClientFormPage({super.key, required this.repository, this.initial});
  final ClientRepository repository;
  final Client? initial;
  @override
  State<ClientFormPage> createState() => _ClientFormPageState();
}

class _ClientFormPageState extends State<ClientFormPage> {
  final form = GlobalKey<FormState>();
  final name = TextEditingController(),
      rnc = TextEditingController(),
      tradeName = TextEditingController(),
      phone = TextEditingController(),
      email = TextEditingController(),
      address = TextEditingController(),
      notes = TextEditingController(),
      latitude = TextEditingController(),
      longitude = TextEditingController();
  String? province, municipality;
  List<CatalogOption> provinces = [], municipalities = [];
  bool busy = false, rncBusy = false, completed = false;
  bool uncertain = false, allowExit = false;
  String? message;
  String? catalogError, consultedRnc;
  bool catalogBusy = false, acknowledgedRncChange = false;
  final saveRate = _RateGate();
  final rncRate = _RateGate();
  late final CatalogRepository catalogs;
  late final PrivateApi api;
  late final int epoch;
  int lookupGeneration = 0;
  int municipalityGeneration = 0;

  @override
  void initState() {
    super.initState();
    api = context.read<PrivateApi>();
    epoch = api.sessionEpoch;
    catalogs = CatalogRepository(api);
    api.addListener(_onSession);
    final initial = widget.initial;
    if (initial != null) {
      name.text = initial.name;
      rnc.text = initial.rnc ?? '';
      tradeName.text = initial.tradeName ?? '';
      phone.text = initial.phone ?? '';
      email.text = initial.email ?? '';
      address.text = initial.address ?? '';
      notes.text = initial.notes ?? '';
      latitude.text = initial.latitude?.toString() ?? '';
      longitude.text = initial.longitude?.toString() ?? '';
      province = initial.province;
      municipality = initial.municipality;
    }
    rnc.addListener(_rncChanged);
    loadProvinces();
  }

  bool get current =>
      mounted && api.canAccessPrivateArea && api.sessionEpoch == epoch;
  void _onSession() {
    if (api.canAccessPrivateArea && api.sessionEpoch == epoch) return;
    if (mounted) setState(() => allowExit = true);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) Navigator.of(context).popUntil((route) => route.isFirst);
    });
  }

  void _rncChanged() {
    if (consultedRnc != null && mounted) {
      setState(() => acknowledgedRncChange = false);
    }
  }

  Future<void> loadProvinces() async {
    if (catalogBusy) return;
    setState(() {
      catalogBusy = true;
      catalogError = null;
    });
    try {
      final result = await catalogs.get('provincias');
      if (!current) return;
      setState(() => provinces = result);
      if (province != null) await loadMunicipalities(province!);
    } on ApiFailure catch (e) {
      if (current) {
        setState(() => catalogError = _catalogError('provincias', e));
      }
    } finally {
      if (current) setState(() => catalogBusy = false);
    }
  }

  Future<void> loadMunicipalities(String value) async {
    final request = ++municipalityGeneration;
    try {
      final result = await catalogs.get('municipios', province: value);
      if (current && request == municipalityGeneration && province == value) {
        setState(() {
          municipalities = result;
          catalogError = null;
        });
      }
    } on ApiFailure catch (e) {
      if (current && request == municipalityGeneration) {
        setState(() => catalogError = _catalogError('municipios', e));
      }
    }
  }

  Future<void> lookup() async {
    if (rncBusy || busy || rncRate.blocked) {
      return;
    }
    final target = rnc.text.trim();
    if (!RegExp(r'^\d{9}(\d{2})?$').hasMatch(target)) {
      setState(() => message = 'El RNC debe tener 9 u 11 dígitos.');
      return;
    }
    final request = ++lookupGeneration;
    setState(() {
      rncBusy = true;
      message = null;
    });
    try {
      final taxpayer = await widget.repository.lookupRnc(target);
      if (!mounted ||
          !current ||
          request != lookupGeneration ||
          rnc.text.trim() != target) {
        return;
      }
      final apply = await showDialog<bool>(
        context: context,
        builder: (dialog) => AlertDialog(
          title: const Text('Contribuyente encontrado'),
          content: Text(
            'Nombre: ${taxpayer.name}\nNombre comercial: ${taxpayer.tradeName ?? 'No disponible'}\nEstado: ${taxpayer.status ?? 'No informado'}\nFacturador electrónico: ${taxpayer.electronicInvoicer ?? 'No informado'}\n¿Usar estos datos en los campos vacíos?',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialog, false),
              child: const Text('Conservar'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(dialog, true),
              child: const Text('Completar'),
            ),
          ],
        ),
      );
      if (!current ||
          request != lookupGeneration ||
          rnc.text.trim() != target ||
          apply != true) {
        return;
      }
      if (name.text.trim().isEmpty) name.text = taxpayer.name;
      if (tradeName.text.trim().isEmpty) {
        tradeName.text = taxpayer.tradeName ?? '';
      }
      setState(() {
        consultedRnc = target;
        acknowledgedRncChange = false;
        message = 'Datos del RNC consultados. Revisa antes de guardar.';
      });
    } on ApiFailure catch (e) {
      if (!current || request != lookupGeneration) return;
      if (e.kind == ApiFailureKind.rateLimited) {
        rncRate.record(e, () {
          if (mounted) setState(() {});
        });
      }
      setState(
        () => message = switch (e.kind) {
          ApiFailureKind.notFound => 'No se encontró ese RNC.',
          ApiFailureKind.invalidResponse =>
            'La respuesta del RNC está incompleta.',
          _ => h2Error(e),
        },
      );
    } finally {
      if (current && request == lookupGeneration) {
        setState(() => rncBusy = false);
      }
    }
  }

  Future<void> save() async {
    if (busy ||
        completed ||
        uncertain ||
        saveRate.blocked ||
        !form.currentState!.validate()) {
      return;
    }
    if (consultedRnc != null &&
        rnc.text.trim() != consultedRnc &&
        !acknowledgedRncChange) {
      setState(
        () => message = 'El RNC cambió después de la consulta. Revisa los datos y confirma antes de guardar.',
      );
      return;
    }
    FocusScope.of(context).unfocus();
    setState(() {
      busy = true;
      message = null;
    });
    final initial = widget.initial;
    final draft = ClientDraft(
      name: name.text,
      rnc: _changedOptional(rnc.text, initial?.rnc),
      tradeName: _changedOptional(tradeName.text, initial?.tradeName),
      phone: _changedOptional(phone.text, initial?.phone),
      email: _changedOptional(email.text, initial?.email),
      address: _changedOptional(address.text, initial?.address),
      province: _changedOptional(province ?? '', initial?.province),
      municipality: _changedOptional(municipality ?? '', initial?.municipality),
      latitude: latitude.text.trim().isEmpty
          ? null
          : double.parse(latitude.text),
      longitude: longitude.text.trim().isEmpty
          ? null
          : double.parse(longitude.text),
      clearLatitude: initial?.latitude != null && latitude.text.trim().isEmpty,
      clearLongitude:
          initial?.longitude != null && longitude.text.trim().isEmpty,
      notes: _changedOptional(notes.text, initial?.notes),
    );
    try {
      if (widget.initial == null) {
        await widget.repository.create(draft);
      } else {
        await widget.repository.update(widget.initial!.id, draft);
      }
      if (!current) return;
      setState(() {
        completed = true;
        message = 'Cliente guardado correctamente.';
      });
      await Future<void>.delayed(const Duration(milliseconds: 900));
      if (mounted && current) {
        setState(() => allowExit = true);
        Navigator.pop(context, true);
      }
    } on ApiFailure catch (e) {
      saveRate.record(e, () {
        if (mounted) setState(() {});
      });
      if (current) {
        setState(() {
          uncertain =
              e.kind == ApiFailureKind.uncertain ||
              e.kind == ApiFailureKind.timeout ||
              e.kind == ApiFailureKind.network;
          message = uncertain
              ? h2Error(const ApiFailure(ApiFailureKind.uncertain))
              : h2Error(e, mutation: true);
        });
      }
    } finally {
      if (current) setState(() => busy = false);
    }
  }

  @override
  void dispose() {
    lookupGeneration++;
    municipalityGeneration++;
    saveRate.dispose();
    rncRate.dispose();
    rnc.removeListener(_rncChanged);
    api.removeListener(_onSession);
    for (final controller in [
      name,
      rnc,
      tradeName,
      phone,
      email,
      address,
      notes,
      latitude,
      longitude,
    ]) {
      controller.dispose();
    }
    catalogs.clear();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => PopScope<bool>(
    canPop:
        allowExit ||
        (!busy && !completed) ||
        !api.canAccessPrivateArea ||
        api.sessionEpoch != epoch,
    child: Scaffold(
      appBar: AppBar(
        title: Text(
          widget.initial == null ? 'Nuevo cliente' : 'Editar cliente',
        ),
      ),
      body: SafeArea(
        child: Form(
          key: form,
          child: ListView(
            padding: const EdgeInsets.all(16),
            children: [
              _field(
                name,
                'Nombre *',
                validator: (v) =>
                    v == null || v.trim().isEmpty ? 'Ingresa un nombre.' : null,
              ),
              Row(
                children: [
                  Expanded(
                    child: _field(
                      rnc,
                      'RNC',
                      keyboard: TextInputType.number,
                      validator: (v) =>
                          v == null ||
                              v.trim().isEmpty ||
                              RegExp(r'^\d{9}(\d{2})?$').hasMatch(v.trim())
                          ? null
                          : 'Usa 9 u 11 dígitos.',
                    ),
                  ),
                  const SizedBox(width: 8),
                  TextButton(
                    onPressed: rncBusy || busy || rncRate.blocked
                        ? null
                        : lookup,
                    child: const Text('Consultar RNC'),
                  ),
                ],
              ),
              if (rncBusy) const LinearProgressIndicator(),
              if (consultedRnc != null && rnc.text.trim() != consultedRnc)
                CheckboxListTile(
                  title: const Text(
                    'El RNC cambió. Revisé los datos autocompletados.',
                  ),
                  value: acknowledgedRncChange,
                  onChanged: (value) =>
                      setState(() => acknowledgedRncChange = value ?? false),
                ),
              if (rncRate.blocked)
                const Text('Consulta RNC en espera por límite de solicitudes.'),
              _field(tradeName, 'Nombre comercial'),
              _field(
                phone,
                'Teléfono',
                keyboard: TextInputType.phone,
                validator: (v) =>
                    v != null &&
                        v.isNotEmpty &&
                        !RegExp(r'^[0-9+() .-]+$').hasMatch(v)
                    ? 'Teléfono no válido.'
                    : null,
              ),
              _field(
                email,
                'Correo',
                keyboard: TextInputType.emailAddress,
                validator: (v) =>
                    v != null &&
                        v.isNotEmpty &&
                        !RegExp(r'^[^\s@]+@[^\s@]+\.[^\s@]+$')
                            .hasMatch(v.trim())
                    ? 'Correo no válido.'
                    : null,
              ),
              _field(address, 'Dirección'),
              DropdownButtonFormField<String>(
                key: ValueKey('province-${provinces.length}-${province ?? ''}'),
                initialValue: provinces.any((e) => e.code == province)
                    ? province
                    : null,
                decoration: const InputDecoration(labelText: 'Provincia'),
                items: [
                  const DropdownMenuItem(
                    value: '',
                    child: Text('Sin provincia'),
                  ),
                  ...provinces.map(
                    (e) => DropdownMenuItem(value: e.code, child: Text(e.name)),
                  ),
                ],
                onChanged: (value) {
                  setState(() {
                    province = value == '' ? null : value;
                    municipality = null;
                    municipalities = [];
                  });
                  municipalityGeneration++;
                  if (value != null && value.isNotEmpty) {
                    loadMunicipalities(value);
                  }
                },
              ),
              DropdownButtonFormField<String>(
                key: ValueKey(
                  'municipality-${municipalities.length}-${municipality ?? ''}',
                ),
                initialValue: municipalities.any((e) => e.code == municipality)
                    ? municipality
                    : null,
                decoration: const InputDecoration(labelText: 'Municipio'),
                items: [
                  const DropdownMenuItem(
                    value: '',
                    child: Text('Sin municipio'),
                  ),
                  ...municipalities.map(
                    (e) => DropdownMenuItem(value: e.code, child: Text(e.name)),
                  ),
                ],
                onChanged: (value) =>
                    setState(() => municipality = value == '' ? null : value),
              ),
              _field(
                latitude,
                'Latitud',
                keyboard: const TextInputType.numberWithOptions(decimal: true),
                validator: (value) => _coordinate(value, -90, 90),
              ),
              _field(
                longitude,
                'Longitud',
                keyboard: const TextInputType.numberWithOptions(decimal: true),
                validator: (value) => _coordinate(value, -180, 180),
              ),
              _field(notes, 'Notas'),
              if (catalogBusy) const LinearProgressIndicator(),
              if (catalogError != null) ...[
                Text(catalogError!),
                TextButton(
                  onPressed: catalogBusy
                      ? null
                      : () {
                          if (province != null && provinces.isNotEmpty) {
                            loadMunicipalities(province!);
                          } else {
                            loadProvinces();
                          }
                        },
                  child: const Text('Reintentar catálogos'),
                ),
              ],
              if (message != null)
                Padding(
                  padding: const EdgeInsets.all(12),
                  child: Text(message!, key: const Key('client-form-message')),
                ),
              if (busy) const LinearProgressIndicator(),
              if (uncertain)
                TextButton(
                  onPressed: () => Navigator.pop(context, false),
                  child: const Text('Volver y actualizar listado'),
                ),
              FilledButton(
                onPressed: busy || completed || uncertain || saveRate.blocked
                    ? null
                    : save,
                child: Text(completed ? 'Guardado' : 'Guardar cliente'),
              ),
            ],
          ),
        ),
      ),
    ),
  );
}

String? _coordinate(String? value, double min, double max) {
  if (value == null || value.trim().isEmpty) return null;
  final number = double.tryParse(value.trim());
  return number != null && number.isFinite && number >= min && number <= max
      ? null
      : 'Ingresa un valor entre $min y $max con punto decimal.';
}

String? _changedOptional(String value, String? initial) {
  final current = value.trim();
  if (current == (initial ?? '')) return null;
  if (initial == null && current.isEmpty) return null;
  return current;
}

Widget _field(
  TextEditingController controller,
  String label, {
  TextInputType? keyboard,
  String? Function(String?)? validator,
}) => Padding(
  padding: const EdgeInsets.only(bottom: 12),
  child: TextFormField(
    controller: controller,
    keyboardType: keyboard,
    decoration: InputDecoration(
      labelText: label,
      border: const OutlineInputBorder(),
    ),
    validator: validator,
  ),
);

class ProductFormPage extends StatefulWidget {
  const ProductFormPage({
    super.key,
    required this.repository,
    required this.catalogs,
    this.initial,
  });
  final ProductRepository repository;
  final CatalogRepository catalogs;
  final Product? initial;
  @override
  State<ProductFormPage> createState() => _ProductFormPageState();
}

class _ProductFormPageState extends State<ProductFormPage> {
  final form = GlobalKey<FormState>();
  final name = TextEditingController(),
      price = TextEditingController(),
      code = TextEditingController(),
      category = TextEditingController(),
      description = TextEditingController();
  List<CatalogOption> taxRates = [], units = [], goodsServices = [];
  String? taxCode, unitCode, goodsCode;
  bool active = true, loadingCatalogs = true, busy = false, completed = false;
  bool uncertain = false, allowExit = false;
  String? message;
  String? catalogError;
  final saveRate = _RateGate();
  late final PrivateApi api;
  late final int epoch;

  @override
  void initState() {
    super.initState();
    api = context.read<PrivateApi>();
    epoch = api.sessionEpoch;
    api.addListener(_onSession);
    final initial = widget.initial;
    if (initial != null) {
      name.text = initial.name;
      price.text = initial.price.toString();
      code.text = initial.code ?? '';
      category.text = initial.category ?? '';
      description.text = initial.description ?? '';
      taxCode = initial.taxRate?.toString();
      unitCode = initial.unitCode?.toString();
      goodsCode = initial.goodsServiceCode?.toString();
      active = initial.active ?? true;
    }
    loadCatalogs();
  }

  bool get current =>
      mounted && api.canAccessPrivateArea && api.sessionEpoch == epoch;
  void _onSession() {
    if (api.canAccessPrivateArea && api.sessionEpoch == epoch) return;
    if (mounted) setState(() => allowExit = true);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) Navigator.of(context).popUntil((route) => route.isFirst);
    });
  }

  Future<void> loadCatalogs() async {
    if (loadingCatalogs && catalogError == null && taxRates.isNotEmpty) return;
    setState(() {
      loadingCatalogs = true;
      catalogError = null;
    });
    try {
      final values = await Future.wait([
        _loadCatalog('tasas_itbis'),
        _loadCatalog('unidades_medida'),
        _loadCatalog('bien_servicio'),
      ]);
      if (!current) return;
      setState(() {
        taxRates = _withExisting(values[0], widget.initial?.taxRate);
        units = _withExisting(values[1], widget.initial?.unitCode);
        goodsServices = _withExisting(
          values[2],
          widget.initial?.goodsServiceCode,
        );
        if (!taxRates.any((e) => e.code == taxCode)) {
          taxCode = taxRates.any((e) => e.code == '18') ? '18' : null;
        }
        if (!units.any((e) => e.code == unitCode)) {
          unitCode = units.any((e) => e.code == '47') ? '47' : null;
        }
        if (!goodsServices.any((e) => e.code == goodsCode)) {
          goodsCode = goodsServices.any((e) => e.code == '1') ? '1' : null;
        }
        if (taxRates.isEmpty || units.isEmpty || goodsServices.isEmpty) {
          catalogError = 'Los catálogos no ofrecen códigos compatibles con el contrato de producto. Reintenta o valida el contrato en H2.1.';
        }
        loadingCatalogs = false;
      });
    } on _CatalogLoadFailure catch (e) {
      if (current) {
        setState(() {
          loadingCatalogs = false;
          catalogError = _catalogError(e.name, e.failure);
        });
      }
    }
  }

  Future<List<CatalogOption>> _loadCatalog(String name) async {
    try {
      return await widget.catalogs.get(name);
    } on ApiFailure catch (error) {
      throw _CatalogLoadFailure(name, error);
    }
  }

  Future<void> save() async {
    if (busy ||
        completed ||
        uncertain ||
        saveRate.blocked ||
        loadingCatalogs ||
        !form.currentState!.validate()) {
      return;
    }
    final tax = int.tryParse(taxCode ?? ''),
        unit = int.tryParse(unitCode ?? ''),
        goods = int.tryParse(goodsCode ?? '');
    if (tax == null ||
        unit == null ||
        goods == null ||
        ![0, 16, 18].contains(tax) ||
        ![1, 2].contains(goods)) {
      setState(
        () =>
            message = 'Selecciona opciones válidas de los catálogos oficiales.',
      );
      return;
    }
    FocusScope.of(context).unfocus();
    setState(() {
      busy = true;
      message = null;
    });
    final draft = ProductDraft(
      name: name.text,
      price: double.parse(price.text.trim()),
      taxRate: tax,
      unitCode: unit,
      goodsServiceCode: goods,
      active: active,
      code: _changedOptional(code.text, widget.initial?.code),
      category: _changedOptional(category.text, widget.initial?.category),
      description: _changedOptional(
        description.text,
        widget.initial?.description,
      ),
    );
    try {
      if (widget.initial == null) {
        await widget.repository.create(draft);
      } else {
        await widget.repository.update(widget.initial!.id, draft);
      }
      if (!current) return;
      setState(() {
        completed = true;
        message = 'Producto guardado correctamente.';
      });
      await Future<void>.delayed(const Duration(milliseconds: 900));
      if (mounted && current) {
        setState(() => allowExit = true);
        Navigator.pop(context, true);
      }
    } on ApiFailure catch (e) {
      saveRate.record(e, () {
        if (mounted) setState(() {});
      });
      if (current) {
        setState(() {
          uncertain =
              e.kind == ApiFailureKind.uncertain ||
              e.kind == ApiFailureKind.timeout ||
              e.kind == ApiFailureKind.network;
          message = uncertain
              ? h2Error(const ApiFailure(ApiFailureKind.uncertain))
              : h2Error(e, mutation: true);
        });
      }
    } finally {
      if (current) setState(() => busy = false);
    }
  }

  @override
  void dispose() {
    saveRate.dispose();
    api.removeListener(_onSession);
    for (final controller in [name, price, code, category, description]) {
      controller.dispose();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => PopScope<bool>(
    canPop:
        allowExit ||
        (!busy && !completed) ||
        !api.canAccessPrivateArea ||
        api.sessionEpoch != epoch,
    child: Scaffold(
      appBar: AppBar(
        title: Text(
          widget.initial == null ? 'Nuevo producto' : 'Editar producto',
        ),
      ),
      body: SafeArea(
        child: Form(
          key: form,
          child: ListView(
            padding: const EdgeInsets.all(16),
            children: [
              _field(
                name,
                'Nombre *',
                validator: (v) => v == null || v.trim().isEmpty
                    ? 'Ingresa un nombre.'
                    : v.length > 80
                    ? 'Máximo 80 caracteres.'
                    : null,
              ),
              _field(
                price,
                'Precio sin ITBIS *',
                keyboard: const TextInputType.numberWithOptions(decimal: true),
                validator: (v) {
                  final value = double.tryParse(v?.trim() ?? '');
                  return value == null || !value.isFinite || value < 0
                      ? 'Usa un número no negativo con punto decimal.'
                      : null;
                },
              ),
              _field(code, 'Código'),
              _field(category, 'Categoría'),
              _field(description, 'Descripción'),
              if (loadingCatalogs) const LinearProgressIndicator(),
              if (catalogError != null) ...[
                Text(catalogError!),
                TextButton(
                  onPressed: loadingCatalogs ? null : loadCatalogs,
                  child: const Text('Reintentar catálogos'),
                ),
              ],
              _catalogDropdown(
                'Tasa ITBIS',
                taxRates,
                taxCode,
                (v) => setState(() => taxCode = v),
              ),
              _catalogDropdown(
                'Unidad de medida',
                units,
                unitCode,
                (v) => setState(() => unitCode = v),
              ),
              _catalogDropdown(
                'Bien o servicio',
                goodsServices,
                goodsCode,
                (v) => setState(() => goodsCode = v),
              ),
              SwitchListTile(
                title: const Text('Activo'),
                value: active,
                onChanged: (v) => setState(() => active = v),
              ),
              if (message != null)
                Padding(
                  padding: const EdgeInsets.all(12),
                  child: Text(message!, key: const Key('product-form-message')),
                ),
              if (busy) const LinearProgressIndicator(),
              if (uncertain)
                TextButton(
                  onPressed: () => Navigator.pop(context, false),
                  child: const Text('Volver y actualizar listado'),
                ),
              FilledButton(
                onPressed:
                    busy ||
                        completed ||
                        uncertain ||
                        saveRate.blocked ||
                        loadingCatalogs ||
                        taxRates.isEmpty ||
                        units.isEmpty ||
                        goodsServices.isEmpty
                    ? null
                    : save,
                child: Text(completed ? 'Guardado' : 'Guardar producto'),
              ),
            ],
          ),
        ),
      ),
    ),
  );
}

List<CatalogOption> _withExisting(List<CatalogOption> options, int? code) {
  if (code == null || options.any((e) => e.code == '$code')) return options;
  return [
    ...options,
    CatalogOption(code: '$code', name: 'Valor guardado ($code)'),
  ];
}

Widget _catalogDropdown(
  String label,
  List<CatalogOption> options,
  String? value,
  ValueChanged<String?> onChanged,
) => Padding(
  padding: const EdgeInsets.only(bottom: 12),
  child: DropdownButtonFormField<String>(
    initialValue: options.any((e) => e.code == value) ? value : null,
    decoration: InputDecoration(
      labelText: label,
      border: const OutlineInputBorder(),
    ),
    items: options
        .map((e) => DropdownMenuItem(value: e.code, child: Text(e.name)))
        .toList(),
    onChanged: options.isEmpty ? null : onChanged,
    validator: (v) => v == null ? 'Selecciona una opción.' : null,
  ),
);
