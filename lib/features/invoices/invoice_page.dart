import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../../core/api/api_failure.dart';
import '../../core/api/page_result.dart';
import '../../core/api/private_api.dart';
import '../catalogs/catalog_repository.dart';
import '../clients/client_repository.dart';
import '../products/product_repository.dart';
import 'invoice_controller.dart';
import 'invoice_history_page.dart';
import 'invoice_location.dart';
import 'invoice_models.dart';
import 'invoice_repository.dart';
import 'uncertain_emission_store.dart';

class InvoicePage extends StatefulWidget {
  const InvoicePage({
    super.key,
    required this.onClients,
    required this.onProducts,
    required this.visible,
    required this.ownerId,
    this.location,
    this.pendingStore,
  });
  final VoidCallback onClients, onProducts;
  final bool visible;
  final String ownerId;
  final InvoiceLocation? location;
  final UncertainEmissionStore? pendingStore;
  @override
  State<InvoicePage> createState() => _InvoicePageState();
}

class _InvoicePageState extends State<InvoicePage> with WidgetsBindingObserver {
  late final PrivateApi api;
  late final InvoiceController controller;
  late final ClientRepository clients;
  late final ProductRepository products;
  late final CatalogRepository catalogs;
  Client? selectedClient;
  final lines = <_Line>[];
  String type = '32';
  bool showHistory = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    api = context.read<PrivateApi>();
    clients = ClientRepository(api);
    products = ProductRepository(api);
    catalogs = CatalogRepository(api);
    controller = InvoiceController(
      repository: InvoiceRepository(api),
      api: api,
      location: widget.location ?? DeviceInvoiceLocation(),
      store: widget.pendingStore ?? SecureUncertainEmissionStore(),
      ownerId: widget.ownerId,
    );
    controller.addListener(_refresh);
    controller.setVisible(widget.visible);
    controller.initialize();
  }

  @override
  void didUpdateWidget(covariant InvoicePage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.visible != widget.visible) {
      controller.setVisible(widget.visible);
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    controller.setForeground(state == AppLifecycleState.resumed);
  }

  void _refresh() {
    if (mounted) setState(() {});
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    controller.removeListener(_refresh);
    controller.dispose();
    super.dispose();
  }

  void _syncDraft() {
    if (controller.editingLocked) return;
    controller.replaceDraft(
      InvoiceDraft(
        type: type,
        clientId: selectedClient?.id,
        clientDisplayName: selectedClient?.name,
        items: lines.map((e) => e.input).toList(),
      ),
    );
  }

  Future<T?> _showPrivateDialog<T>({
    required Widget Function(BuildContext) builder,
  }) async {
    final epoch = api.sessionEpoch;
    if (!api.canAccessPrivateArea) return null;
    BuildContext? dialogContext;
    var active = true;
    void closeOnSessionChange() {
      if (!active || (api.canAccessPrivateArea && api.sessionEpoch == epoch)) {
        return;
      }
      WidgetsBinding.instance.addPostFrameCallback((_) {
        final current = dialogContext;
        if (active && current != null && current.mounted) {
          Navigator.of(current, rootNavigator: true).pop();
        }
      });
    }

    api.addListener(closeOnSessionChange);
    try {
      return await showDialog<T>(
        context: context,
        builder: (dialog) {
          dialogContext = dialog;
          closeOnSessionChange();
          return builder(dialog);
        },
      );
    } finally {
      active = false;
      api.removeListener(closeOnSessionChange);
    }
  }

  Future<void> _chooseClient() async {
    final selected = await _showPrivateDialog<Client>(
      builder: (_) => _PagedPicker<Client>(
        title: 'Seleccionar cliente',
        loader: (q, page) => clients.list(query: q, page: page),
        label: (c) => c.name,
        detail: (c) => c.rnc ?? 'Sin RNC',
      ),
    );
    if (!mounted || selected == null || controller.editingLocked) return;
    setState(() {
      selectedClient = selected;
      _syncDraft();
    });
  }

  Future<void> _chooseProduct() async {
    final selected = await _showPrivateDialog<Product>(
      builder: (_) => _PagedPicker<Product>(
        title: 'Seleccionar producto activo',
        loader: (q, page) => products.list(query: q, page: page),
        label: (p) => p.name,
        detail: (p) => p.active == true ? 'RD\$ ${p.price}' : 'Inactivo',
        enabled: (p) => p.active == true,
      ),
    );
    if (!mounted || selected == null || controller.editingLocked) return;
    setState(() {
      lines.add(
        _Line(
          selected.name,
          InvoiceItemInput.product(productId: selected.id, quantity: 1),
        ),
      );
      _syncDraft();
    });
  }

  Future<void> _addManual() async {
    final epoch = api.sessionEpoch;
    try {
      final values = await Future.wait([
        catalogs.get('tasas_itbis'),
        catalogs.get('unidades_medida'),
        catalogs.get('bien_servicio'),
      ]);
      if (!mounted ||
          !api.canAccessPrivateArea ||
          api.sessionEpoch != epoch ||
          controller.editingLocked) {
        return;
      }
      final line = await _showPrivateDialog<_Line>(
        builder: (_) => _ManualLineDialog(
          taxes: values[0],
          units: values[1],
          kinds: values[2],
        ),
      );
      if (!mounted || line == null || controller.editingLocked) return;
      setState(() {
        lines.add(line);
        _syncDraft();
      });
    } on ApiFailure {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('No se pudieron cargar los catálogos. Reintenta.'),
          ),
        );
      }
    }
  }

  Future<void> _editLine(int index) async {
    final result = await _showPrivateDialog<InvoiceItemInput>(
      builder: (_) => _QuantityDialog(input: lines[index].input),
    );
    if (!mounted || result == null || controller.editingLocked) return;
    setState(() {
      lines[index] = _Line(lines[index].label, result);
      _syncDraft();
    });
  }

  Future<void> _calculate() async {
    FocusScope.of(context).unfocus();
    if (type == '31' &&
        (selectedClient == null ||
            !RegExp(r'^\d{9}(\d{2})?$').hasMatch(selectedClient!.rnc ?? '') ||
            selectedClient!.name.trim().isEmpty)) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'El tipo 31 requiere cliente con RNC de 9 u 11 dígitos y razón social.',
          ),
        ),
      );
      return;
    }
    await controller.calculate();
  }

  Future<void> _confirmIssue() async {
    final ticket = controller.beginConfirmation();
    if (ticket == null) return;
    final calc = ticket.calculation;
    final accepted = await _showPrivateDialog<bool>(
      builder: (_) => AlertDialog(
        title: const Text('Confirmar emisión electrónica'),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('Tipo e-CF: ${ticket.draft.type}'),
              Text(
                'Receptor: ${ticket.draft.clientDisplayName ?? 'Consumidor final'}',
              ),
              Text('Líneas: ${ticket.draft.items.length}'),
              Text('Total calculado por el servidor: RD\$ ${calc.total}'),
              const SizedBox(height: 12),
              const Text(
                'Se solicitará la ubicación actual del dispositivo antes de transmitir.',
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Emitir una vez'),
          ),
        ],
      ),
    );
    if (!mounted || accepted != true) {
      controller.cancelConfirmation(ticket);
      return;
    }
    await controller.issueConfirmed(ticket);
  }

  Future<void> _startNew() async {
    if (!controller.canStartNew) return;
    if (controller.status?.isFinal != true) {
      final proceed = await _showPrivateDialog<bool>(
        builder: (_) => AlertDialog(
          title: const Text('Seguimiento DGII pendiente'),
          content: const Text(
            'La factura fue recibida, pero DGII aún no confirmó un estado final. Podrás consultar su estado en el portal académico.',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: const Text('Cancelar'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(context, true),
              child: const Text('Nueva factura'),
            ),
          ],
        ),
      );
      if (!mounted || proceed != true) return;
    }
    if (!controller.startNewInvoice()) return;
    setState(() {
      selectedClient = null;
      lines.clear();
      type = '32';
    });
  }

  @override
  Widget build(BuildContext context) => showHistory
      ? InvoiceHistoryPage(onNew: () => setState(() => showHistory = false))
      : ListView(
          key: const Key('invoice-scroll'),
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 32),
          children: [
            TextButton.icon(
              onPressed: () => setState(() => showHistory = true),
              icon: const Icon(Icons.history),
              label: const Text('Historial de facturas'),
            ),
            Text(
              'Nueva factura electrónica',
              style: Theme.of(context).textTheme.titleLarge,
            ),
            const SizedBox(height: 12),
            if (controller.loadingPending) const LinearProgressIndicator(),
            if (controller.storageUnavailable)
              FilledButton.tonal(
                onPressed: controller.loadingPending
                    ? null
                    : controller.retryStorageRead,
                child: const Text('Reintentar almacenamiento seguro'),
              ),
            if (controller.pendingUid != null) ...[
              const Text(
                'Hay una emisión pendiente de comprobación. No se enviará otra factura.',
              ),
              if (controller.issued == null)
                FilledButton.tonal(
                  onPressed: controller.recovering
                      ? null
                      : controller.recoverPending,
                  child: const Text('Comprobar emisión por UID'),
                ),
              if (controller.issued != null)
                FilledButton.tonal(
                  onPressed: controller.recovering
                      ? null
                      : controller.retryMarkerCleanup,
                  child: const Text('Reintentar limpieza del marcador'),
                ),
            ],
            if (controller.issued != null) ...[
              _IssuedResult(controller: controller),
              FilledButton.tonal(
                onPressed: controller.canStartNew ? _startNew : null,
                child: const Text('Nueva factura'),
              ),
              const SizedBox(height: 16),
            ],
            if (controller.issued == null && controller.pendingUid == null) ...[
              DropdownButtonFormField<String>(
                initialValue: type,
                decoration: const InputDecoration(labelText: 'Tipo de e-CF'),
                items: const [
                  DropdownMenuItem(
                    value: '31',
                    child: Text('31 · Crédito fiscal'),
                  ),
                  DropdownMenuItem(value: '32', child: Text('32 · Consumo')),
                ],
                onChanged: controller.editingLocked
                    ? null
                    : (value) {
                        if (value == null) return;
                        setState(() {
                          type = value;
                          _syncDraft();
                        });
                      },
              ),
              const SizedBox(height: 12),
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(12),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        selectedClient == null
                            ? 'Sin cliente seleccionado'
                            : 'Cliente: ${selectedClient!.name}',
                      ),
                      if (type == '31')
                        const Text(
                          'Obligatorio: RNC de 9 u 11 dígitos y razón social.',
                        ),
                      Wrap(
                        spacing: 8,
                        children: [
                          TextButton(
                            onPressed: controller.editingLocked
                                ? null
                                : _chooseClient,
                            child: const Text('Buscar cliente'),
                          ),
                          TextButton(
                            onPressed: widget.onClients,
                            child: const Text('Ir a Clientes'),
                          ),
                          if (type == '32' && selectedClient != null)
                            TextButton(
                              onPressed: controller.editingLocked
                                  ? null
                                  : () => setState(() {
                                      selectedClient = null;
                                      _syncDraft();
                                    }),
                              child: const Text('Quitar cliente'),
                            ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 12),
              Text('Líneas', style: Theme.of(context).textTheme.titleMedium),
              for (var i = 0; i < lines.length; i++)
                Card(
                  child: ListTile(
                    title: Text(lines[i].label),
                    subtitle: Text(
                      'Cantidad: ${lines[i].input.quantity} · Descuento: ${lines[i].input.discount}',
                    ),
                    trailing: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        IconButton(
                          tooltip: 'Editar línea',
                          icon: const Icon(Icons.edit_outlined),
                          onPressed: controller.editingLocked
                              ? null
                              : () => _editLine(i),
                        ),
                        IconButton(
                          tooltip: 'Eliminar línea',
                          icon: const Icon(Icons.delete_outline),
                          onPressed: controller.editingLocked
                              ? null
                              : () => setState(() {
                                  lines.removeAt(i);
                                  _syncDraft();
                                }),
                        ),
                      ],
                    ),
                  ),
                ),
              Wrap(
                spacing: 8,
                children: [
                  OutlinedButton(
                    onPressed: controller.editingLocked ? null : _chooseProduct,
                    child: const Text('Agregar producto'),
                  ),
                  OutlinedButton(
                    onPressed: controller.editingLocked ? null : _addManual,
                    child: const Text('Agregar línea manual'),
                  ),
                  TextButton(
                    onPressed: widget.onProducts,
                    child: const Text('Ir a Productos'),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              FilledButton.tonal(
                onPressed:
                    controller.calculating ||
                        controller.editingLocked ||
                        controller.isRateLimited ||
                        lines.isEmpty
                    ? null
                    : _calculate,
                child: const Text('Calcular con el servidor'),
              ),
              if (controller.calculating) const LinearProgressIndicator(),
              if (controller.calculation != null)
                _CalculationSummary(controller.calculation!),
              FilledButton(
                onPressed: controller.canIssue ? _confirmIssue : null,
                child: const Text('Revisar y emitir'),
              ),
            ],
            if (controller.sending ||
                controller.recovering ||
                controller.polling)
              const LinearProgressIndicator(),
            if (controller.notice != null) Text(controller.notice!),
            if (controller.locationFailure != null)
              Text(_locationMessage(controller.locationFailure!)),
            if (controller.error != null)
              Text(_failureMessage(controller.error!)),
            const SizedBox(height: 24),
          ],
        );
}

class _Line {
  const _Line(this.label, this.input);
  final String label;
  final InvoiceItemInput input;
}

class _PagedPicker<T> extends StatefulWidget {
  const _PagedPicker({
    required this.title,
    required this.loader,
    required this.label,
    required this.detail,
    this.enabled,
  });
  final String title;
  final Future<PageResult<T>> Function(String, int) loader;
  final String Function(T) label, detail;
  final bool Function(T)? enabled;
  @override
  State<_PagedPicker<T>> createState() => _PagedPickerState<T>();
}

class _PagedPickerState<T> extends State<_PagedPicker<T>> {
  final search = TextEditingController();
  PageResult<T>? result;
  ApiFailure? error;
  bool busy = false;
  int generation = 0;
  @override
  void initState() {
    super.initState();
    _load(1);
  }

  @override
  void dispose() {
    generation++;
    search.dispose();
    super.dispose();
  }

  Future<void> _load(int page) async {
    final current = ++generation;
    setState(() {
      busy = true;
      error = null;
    });
    try {
      final value = await widget.loader(search.text.trim(), page);
      if (mounted && current == generation) setState(() => result = value);
    } on ApiFailure catch (e) {
      if (mounted && current == generation) setState(() => error = e);
    } finally {
      if (mounted && current == generation) setState(() => busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => Dialog(
    child: SizedBox(
      width: 520,
      height: 500,
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          children: [
            Text(widget.title, style: Theme.of(context).textTheme.titleMedium),
            TextField(
              controller: search,
              onSubmitted: (_) => _load(1),
              decoration: InputDecoration(
                labelText: 'Buscar',
                suffixIcon: IconButton(
                  icon: const Icon(Icons.search),
                  onPressed: () => _load(1),
                ),
              ),
            ),
            if (busy) const LinearProgressIndicator(),
            if (error != null) Text(_failureMessage(error!)),
            Expanded(
              child: result == null
                  ? const SizedBox.shrink()
                  : result!.items.isEmpty
                  ? const Center(child: Text('No hay registros.'))
                  : ListView.builder(
                      itemCount: result!.items.length,
                      itemBuilder: (context, index) {
                        final item = result!.items[index];
                        return ListTile(
                          title: Text(widget.label(item)),
                          subtitle: Text(widget.detail(item)),
                          onTap: widget.enabled?.call(item) == false
                              ? null
                              : () => Navigator.pop(context, item),
                        );
                      },
                    ),
            ),
            Wrap(
              alignment: WrapAlignment.spaceBetween,
              children: [
                TextButton(
                  onPressed: busy || result == null || result!.page <= 1
                      ? null
                      : () => _load(result!.page - 1),
                  child: const Text('Anterior'),
                ),
                Text(
                  result == null
                      ? ''
                      : 'Página ${result!.page} · ${result!.total} registros',
                ),
                TextButton(
                  onPressed: busy || result == null || !result!.hasNext
                      ? null
                      : () => _load(result!.page + 1),
                  child: const Text('Siguiente'),
                ),
              ],
            ),
          ],
        ),
      ),
    ),
  );
}

class _QuantityDialog extends StatefulWidget {
  const _QuantityDialog({required this.input});
  final InvoiceItemInput input;
  @override
  State<_QuantityDialog> createState() => _QuantityDialogState();
}

class _QuantityDialogState extends State<_QuantityDialog> {
  late final quantity = TextEditingController(text: '${widget.input.quantity}');
  late final discount = TextEditingController(text: '${widget.input.discount}');
  String? error;
  @override
  void dispose() {
    quantity.dispose();
    discount.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: const Text('Cantidad y descuento'),
    content: Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        TextField(
          controller: quantity,
          keyboardType: const TextInputType.numberWithOptions(decimal: true),
          decoration: const InputDecoration(labelText: 'Cantidad'),
        ),
        TextField(
          controller: discount,
          keyboardType: const TextInputType.numberWithOptions(decimal: true),
          decoration: const InputDecoration(labelText: 'Descuento'),
        ),
        if (error != null) Text(error!),
      ],
    ),
    actions: [
      TextButton(
        onPressed: () => Navigator.pop(context),
        child: const Text('Cancelar'),
      ),
      FilledButton(
        onPressed: () {
          final q = double.tryParse(quantity.text.trim());
          final d = double.tryParse(discount.text.trim());
          if (q == null ||
              !q.isFinite ||
              q <= 0 ||
              d == null ||
              !d.isFinite ||
              d < 0) {
            setState(
              () => error =
                  'Introduce cantidad positiva y descuento no negativo.',
            );
            return;
          }
          final old = widget.input;
          Navigator.pop(
            context,
            old.productId != null
                ? InvoiceItemInput.product(
                    productId: old.productId!,
                    quantity: q,
                    discount: d,
                  )
                : InvoiceItemInput.manual(
                    description: old.description!,
                    quantity: q,
                    unitPrice: old.unitPrice!,
                    taxRate: old.taxRate!,
                    goodsService: old.goodsService!,
                    unitCode: old.unitCode!,
                    discount: d,
                  ),
          );
        },
        child: const Text('Guardar'),
      ),
    ],
  );
}

class _ManualLineDialog extends StatefulWidget {
  const _ManualLineDialog({
    required this.taxes,
    required this.units,
    required this.kinds,
  });
  final List<CatalogOption> taxes, units, kinds;
  @override
  State<_ManualLineDialog> createState() => _ManualLineDialogState();
}

class _ManualLineDialogState extends State<_ManualLineDialog> {
  final description = TextEditingController(),
      price = TextEditingController(),
      quantity = TextEditingController(text: '1'),
      discount = TextEditingController(text: '0');
  String? tax, unit, kind, error;
  @override
  void dispose() {
    description.dispose();
    price.dispose();
    quantity.dispose();
    discount.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: const Text('Línea manual'),
    content: SizedBox(
      width: 480,
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: description,
              decoration: const InputDecoration(labelText: 'Descripción'),
            ),
            for (final pair in <(String, TextEditingController)>[
              ('Precio unitario', price),
              ('Cantidad', quantity),
              ('Descuento', discount),
            ])
              TextField(
                controller: pair.$2,
                keyboardType: const TextInputType.numberWithOptions(
                  decimal: true,
                ),
                inputFormatters: [
                  FilteringTextInputFormatter.allow(RegExp(r'[0-9.]')),
                ],
                decoration: InputDecoration(labelText: pair.$1),
              ),
            _option(
              'Tasa ITBIS',
              widget.taxes,
              tax,
              (v) => setState(() => tax = v),
            ),
            _option(
              'Unidad de medida',
              widget.units,
              unit,
              (v) => setState(() => unit = v),
            ),
            _option(
              'Bien o servicio',
              widget.kinds,
              kind,
              (v) => setState(() => kind = v),
            ),
            if (error != null) Text(error!),
          ],
        ),
      ),
    ),
    actions: [
      TextButton(
        onPressed: () => Navigator.pop(context),
        child: const Text('Cancelar'),
      ),
      FilledButton(
        onPressed: () {
          final p = double.tryParse(price.text),
              q = double.tryParse(quantity.text),
              d = double.tryParse(discount.text);
          final t = int.tryParse(tax ?? ''),
              u = int.tryParse(unit ?? ''),
              k = int.tryParse(kind ?? '');
          if (description.text.trim().isEmpty ||
              p == null ||
              !p.isFinite ||
              p < 0 ||
              q == null ||
              !q.isFinite ||
              q <= 0 ||
              d == null ||
              !d.isFinite ||
              d < 0 ||
              t == null ||
              u == null ||
              k == null) {
            setState(
              () =>
                  error = 'Completa descripción, importes y catálogos válidos.',
            );
            return;
          }
          Navigator.pop(
            context,
            _Line(
              description.text.trim(),
              InvoiceItemInput.manual(
                description: description.text.trim(),
                unitPrice: p,
                quantity: q,
                discount: d,
                taxRate: t,
                unitCode: u,
                goodsService: k,
              ),
            ),
          );
        },
        child: const Text('Agregar'),
      ),
    ],
  );

  Widget _option(
    String label,
    List<CatalogOption> options,
    String? value,
    ValueChanged<String?> onChanged,
  ) => DropdownButtonFormField<String>(
    initialValue: value,
    isExpanded: true,
    decoration: InputDecoration(labelText: label),
    items: options
        .map((o) => DropdownMenuItem(value: o.code, child: Text(o.name)))
        .toList(),
    onChanged: onChanged,
  );
}

class _CalculationSummary extends StatelessWidget {
  const _CalculationSummary(this.value);
  final InvoiceCalculation value;
  @override
  Widget build(BuildContext context) => Card(
    child: Padding(
      padding: const EdgeInsets.all(12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Cálculo del servidor',
            style: Theme.of(context).textTheme.titleMedium,
          ),
          Text('Líneas: ${value.itemCount} · Subtotal: ${value.subtotal}'),
          Text('Descuentos: ${value.discounts}'),
          Text('Gravado 18%: ${value.taxable18} · ITBIS 18%: ${value.tax18}'),
          Text('Gravado 16%: ${value.taxable16} · ITBIS 16%: ${value.tax16}'),
          Text('Exento: ${value.exempt} · ITBIS total: ${value.totalTax}'),
          Text(
            'Total: RD\$ ${value.total}',
            style: Theme.of(context).textTheme.titleMedium,
          ),
          Text(
            value.validToIssue ? 'Válida para emitir' : 'No válida para emitir',
          ),
          for (final warning in value.warnings) Text('Aviso: $warning'),
        ],
      ),
    ),
  );
}

class _IssuedResult extends StatelessWidget {
  const _IssuedResult({required this.controller});
  final InvoiceController controller;
  @override
  Widget build(BuildContext context) {
    final invoice = controller.issued!;
    final status = controller.status;
    final dgiiState = status?.dgiiStatus ?? invoice.dgiiStatus;
    final finalState = status?.isFinal ?? invoice.isFinal;
    final rejectionReason = dgiiState == 'rechazado'
        ? _sanitizedDgiiText(status?.message)
        : null;
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Factura recibida',
              style: Theme.of(context).textTheme.titleMedium,
            ),
            Text('NCF: ${status?.ncf ?? invoice.ncf}'),
            Text('Estado DGII: ${status?.name ?? invoice.dgiiStatus}'),
            Text(
              finalState
                  ? dgiiState == 'rechazado'
                        ? 'Rechazada por DGII (estado final)'
                        : 'Estado final'
                  : 'Seguimiento pendiente',
            ),
            if (rejectionReason != null) Text('Motivo DGII: $rejectionReason'),
            if (dgiiState == 'rechazado' && rejectionReason == null)
              const Text(
                'La DGII rechazó la factura; consulta el detalle en el portal académico.',
              ),
            if (status?.suggestion != null && dgiiState != 'rechazado')
              Text(_sanitizedDgiiText(status!.suggestion) ?? ''),
            if (!finalState)
              TextButton(
                onPressed: controller.polling ? null : controller.resumePolling,
                child: const Text('Continuar seguimiento'),
              ),
          ],
        ),
      ),
    );
  }
}

String? _sanitizedDgiiText(String? raw) {
  if (raw == null) return null;
  var text = raw.replaceAll(RegExp(r'[\x00-\x1f\x7f]'), ' ').trim();
  if (text.isEmpty) return null;
  text = text.replaceAll(
    RegExp(r'https?://\S+', caseSensitive: false),
    '[enlace oculto]',
  );
  text = text.replaceAll(
    RegExp(r'\b[\w.+-]+@[\w.-]+\.[A-Za-z]{2,}\b'),
    '[correo oculto]',
  );
  text = text.replaceAll(
    RegExp(
      r'\b(?:[A-Za-z]{1,3}\d{8,}|\d{9,11}|[0-9a-f]{8}-[0-9a-f-]{27,})\b',
      caseSensitive: false,
    ),
    '[identificador oculto]',
  );
  text = text.replaceAll(
    RegExp(
      r'\b(?:token|clave|password|contraseña|rnc|cédula|cedula|uid|ncf)\s*[:=]\s*\S+',
      caseSensitive: false,
    ),
    '[dato reservado]',
  );
  text = text.replaceAll(
    RegExp(r'\b-?\d{1,3}\.\d{4,}\b'),
    '[dato numérico oculto]',
  );
  return text.length > 240 ? '${text.substring(0, 240)}…' : text;
}

String _locationMessage(LocationFailure error) => switch (error.kind) {
  LocationFailureKind.serviceDisabled =>
    'Activa el servicio de ubicación del dispositivo y reintenta.',
  LocationFailureKind.denied =>
    'Permite ubicación mientras usas la aplicación para emitir.',
  LocationFailureKind.deniedForever =>
    'Habilita el permiso de ubicación desde Ajustes de Android.',
  LocationFailureKind.timeout =>
    'No se obtuvo una ubicación actual a tiempo. Reintenta.',
  LocationFailureKind.unavailable =>
    'La ubicación no está disponible. Revisa GPS y permisos.',
  LocationFailureKind.invalid =>
    'La ubicación recibida no es válida. Reintenta.',
};

String _failureMessage(ApiFailure error) => switch (error.kind) {
  ApiFailureKind.validation => 'El servidor rechazó los datos (HTTP 422). Revisa el formulario y vuelve a calcular.',
  ApiFailureKind.rateLimited =>
    'Demasiadas solicitudes (HTTP 429). Espera antes de reintentar.',
  ApiFailureKind.unauthorized =>
    'La sesión ya no es válida. Inicia sesión de nuevo.',
  ApiFailureKind.uncertain =>
    'Resultado de emisión incierto. Comprueba por UID; no reemitas.',
  ApiFailureKind.server =>
    'El servidor no pudo completar la solicitud. Reintenta más tarde.',
  _ => 'No se pudo completar la operación. Revisa la conexión y reintenta.',
};
