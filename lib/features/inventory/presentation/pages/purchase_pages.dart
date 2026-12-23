import 'dart:async';

import 'package:argos_app/core/utils/date_labels.dart';
import 'package:argos_app/core/utils/photo_image.dart';
import 'package:argos_app/core/utils/toast.dart';
import 'package:argos_app/features/hospitality/models/reservation.dart' show money;
import 'package:argos_app/features/inventory/data/linens_repository.dart';
import 'package:argos_app/features/inventory/models/linens.dart';
import 'package:argos_app/features/inventory/presentation/pages/inventory_page.dart';
import 'package:argos_app/features/inventory/presentation/pages/purchase_form_page.dart';
import 'package:argos_app/features/inventory/presentation/widgets/inventory_access.dart';
import 'package:argos_app/features/tasks/presentation/widgets/task_photos.dart' show fileUrlProvider;
import 'package:argos_app/features/tickets/presentation/widgets/draft_photos.dart';
import 'package:argos_app/features/uploads/data/repositories/upload_queue.dart';
import 'package:argos_app/features/uploads/presentation/providers/upload_providers.dart';
import 'package:design_system/design_system.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:uuid/uuid.dart';

/// Compras registradas, de la más reciente a la más vieja.
class PurchasesPage extends ConsumerWidget {
  const PurchasesPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final currency = InventoryAccess.of(ref).currency;
    return Scaffold(
      backgroundColor: CustomColors.background,
      body: SafeArea(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(8, 16, 16, 8),
              child: Row(
                children: [
                  AppIconButton(icon: CustomIcons.arrowBack, semanticLabel: 'Volver', onPressed: () => context.pop()),
                  Expanded(child: Text('Compras', style: CustomTypography.pageTitle)),
                  AppIconButton(
                    icon: CustomIcons.add,
                    semanticLabel: 'Registrar compra',
                    onPressed: () => context.push('/inventory/purchases/new'),
                  ),
                ],
              ),
            ),
            Expanded(
              child: InventoryAsyncList(
                value: ref.watch(purchasesProvider),
                onRefresh: () => ref.refresh(purchasesProvider.future).then((_) {}, onError: (_) {}),
                builder: (list) => [
                  if (list.isEmpty)
                    const EmptyState(
                      icon: Icons.receipt_long_outlined,
                      title: 'Sin compras todavía',
                      message: 'Registra la primera con el botón + y guarda ahí su factura.',
                    )
                  else
                    PurchaseList(purchases: list, currency: currency),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Tarjeta con compras; cada una abre su detalle.
class PurchaseList extends StatelessWidget {
  const PurchaseList({super.key, required this.purchases, required this.currency});

  final List<Purchase> purchases;
  final String currency;

  @override
  Widget build(BuildContext context) => AppCard(
    padding: EdgeInsets.zero,
    child: Column(
      children: [
        for (final (i, p) in purchases.indexed) ...[
          if (i > 0) Divider(height: 1, color: CustomColors.divider),
          AppListTile(
            icon: Icons.receipt_long_outlined,
            title: p.supplier,
            subtitle: [
              DateLabels.shortDate(p.purchasedOn),
              p.summary,
              if (p.invoices.isEmpty && !p.voided) 'sin factura',
            ].join(' · '),
            trailing: p.voided
                ? const StatusBadge(label: 'Anulada', variant: StatusBadgeVariant.incident)
                : Text(money(p.total, currency), style: CustomTypography.data.copyWith(fontSize: 15)),
            onTap: () => context.push('/inventory/purchases/${p.id}'),
          ),
        ],
      ],
    ),
  );
}

/// Una compra: artículos, precio, factura, y corregir o anular.
class PurchaseDetailPage extends ConsumerStatefulWidget {
  const PurchaseDetailPage({super.key, required this.purchaseId});

  final String purchaseId;

  @override
  ConsumerState<PurchaseDetailPage> createState() => _PurchaseDetailPageState();
}

class _PurchaseDetailPageState extends ConsumerState<PurchaseDetailPage> {
  // Un borrador por tanda: al ligarse a la compra se empieza otro.
  var _draft = DraftPhotos(const Uuid().v4(), entity: 'purchase');
  late final UploadQueue _queue = ref.read(uploadQueueProvider);
  var _busy = false;

  @override
  void initState() {
    super.initState();
    _queue;
  }

  @override
  void dispose() {
    unawaited(_draft.discard(_queue));
    super.dispose();
  }

  Future<void> _run(Future<void> Function() action, String done) async {
    setState(() => _busy = true);
    try {
      await action();
      refreshInventory(ref);
      if (mounted) showToast(context, done);
    } on Object catch (e) {
      if (mounted) showToast(context, inventoryError(e));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _attach(List<String> files) => _run(() async {
    await ref.read(linensRepositoryProvider).updatePurchase(widget.purchaseId, addInvoiceFileIds: files);
    final sent = _draft;
    setState(() => _draft = DraftPhotos(const Uuid().v4(), entity: 'purchase'));
    unawaited(sent.discard(_queue));
  }, 'Factura guardada.');

  Future<void> _void(Purchase p) async {
    final ok = await showConfirmSheet(
      context,
      title: 'Anular esta compra',
      message: 'Se restan de la bodega: ${p.summary}. La compra queda en el historial como anulada.',
      confirmLabel: 'Anular',
      destructive: true,
    );
    if (ok) await _run(() => ref.read(linensRepositoryProvider).voidPurchase(p.id), 'Compra anulada.');
  }

  Future<void> _edit(Purchase p) async {
    final done = await showArgosSheet<bool>(context, builder: (_) => _EditSheet(purchase: p));
    if (done == true && mounted) {
      refreshInventory(ref);
      showToast(context, 'Compra corregida.');
    }
  }

  @override
  Widget build(BuildContext context) {
    final currency = InventoryAccess.of(ref).currency;
    final async = ref.watch(purchasesProvider);
    final p = async.valueOrNull?.where((p) => p.id == widget.purchaseId).firstOrNull;
    if (p == null) {
      return FormScaffold(
        title: 'Compra',
        onBack: () => context.pop(),
        children: [
          if (async.isLoading)
            const Skeleton(width: double.infinity, height: 160, radius: CustomDimensions.radiusCard)
          else
            ErrorState(
              message: async.hasError ? inventoryError(async.error!) : 'No encontramos esta compra.',
              onRetry: () => ref.invalidate(purchasesProvider),
            ),
        ],
      );
    }
    final photos = _draft.of(ref);
    final ready = photos.isNotEmpty && DraftPhotos.allUploaded(photos);
    return DetailScaffold(
      overline: 'Compra',
      title: p.supplier,
      subtitle: '${DateLabels.shortDate(p.purchasedOn)} · ${p.warehouse}',
      status: p.voided ? const StatusBadge(label: 'Anulada', variant: StatusBadgeVariant.incident) : null,
      onBack: () => context.pop(),
      footer: photos.isEmpty
          ? null
          : PrimaryButton(
              label: ready ? 'Guardar factura' : 'Subiendo la factura…',
              isLoading: _busy,
              onPressed: ready && !_busy ? () => _attach(DraftPhotos.fileIds(photos)) : null,
            ),
      children: [
        AppCard(
          padding: EdgeInsets.zero,
          child: Column(
            children: [
              for (final l in p.items) ...[
                AppListTile(
                  leading: inventoryCategoryTile(l.category, size: 36),
                  title: l.name,
                  subtitle: '${qtyWithUnit(l.qty, l.unit)} × ${money(l.unitCost, currency)}',
                  trailing: Text(money(l.qty * l.unitCost, currency), style: CustomTypography.data.copyWith(fontSize: 15)),
                ),
                Divider(height: 1, color: CustomColors.divider),
              ],
              Padding(
                padding: const EdgeInsets.all(16),
                child: Row(
                  children: [
                    Expanded(child: Text('Total', style: CustomTypography.cardTitle)),
                    Text(
                      money(p.total, currency),
                      style: CustomTypography.garamond(fontSize: 24, height: 1, color: CustomColors.primary),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 22),
        const SectionHeader(title: 'Factura'),
        const SizedBox(height: 10),
        if (p.invoiceNumber != null) ...[
          Text('Número ${p.invoiceNumber}', style: CustomTypography.body),
          const SizedBox(height: 10),
        ],
        if (p.invoices.isNotEmpty) ...[
          Wrap(spacing: 10, runSpacing: 10, children: [for (final f in p.invoices) _InvoiceThumb(invoice: f)]),
          const SizedBox(height: 12),
        ],
        if (!p.voided)
          DraftPhotoGrid(
            photos: photos,
            addLabel: p.invoices.isEmpty ? 'Fotografiar' : 'Otra hoja',
            onAdd: () => _draft.take(context, ref, module: 'inventory', kind: 'invoice', title: 'Factura'),
          )
        else if (p.invoices.isEmpty)
          Text('Sin foto de la factura.', style: CustomTypography.bodySmall),
        if (p.note != null) ...[
          const SizedBox(height: 22),
          const SectionHeader(title: 'Notas'),
          const SizedBox(height: 10),
          Text(p.note!, style: CustomTypography.body),
        ],
        if (p.createdBy != null) ...[
          const SizedBox(height: 16),
          Text('Registrada por ${p.createdBy}', style: CustomTypography.bodySmall),
        ],
        if (!p.voided) ...[
          const SizedBox(height: 24),
          SecondaryButton(label: 'Corregir datos', onPressed: _busy ? null : () => _edit(p)),
          const SizedBox(height: 8),
          Center(
            child: TextButton(
              onPressed: _busy ? null : () => _void(p),
              child: const Text('Anular compra', style: TextStyle(color: CustomColors.error)),
            ),
          ),
        ],
      ],
    );
  }
}

class _InvoiceThumb extends ConsumerWidget {
  const _InvoiceThumb({required this.invoice});

  final PurchaseInvoice invoice;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final url = ref.watch(fileUrlProvider(invoice.fileId)).valueOrNull;
    final fallback = Container(
      color: CustomColors.neutralSoft,
      alignment: Alignment.center,
      child: Icon(
        invoice.isImage ? CustomIcons.photo : Icons.picture_as_pdf_outlined,
        size: 30,
        color: CustomColors.tealMuted,
      ),
    );
    return Semantics(
      button: true,
      label: 'Ver factura',
      child: GestureDetector(
        onTap: url == null
            ? null
            : () => invoice.isImage
                  ? _view(context, uploadedPhoto(url))
                  : launchUrl(Uri.parse(url), mode: LaunchMode.externalApplication),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(CustomDimensions.radiusMd),
          child: SizedBox(
            width: 92,
            height: 120,
            child: url != null && invoice.isImage
                ? Image(image: uploadedPhoto(url), fit: BoxFit.cover, errorBuilder: (_, _, _) => fallback)
                : fallback,
          ),
        ),
      ),
    );
  }

  static void _view(BuildContext context, ImageProvider image) => showDialog<void>(
    context: context,
    barrierColor: Colors.black87,
    builder: (dialogContext) => Dialog.fullscreen(
      backgroundColor: Colors.black,
      child: Stack(
        children: [
          Positioned.fill(
            child: InteractiveViewer(maxScale: 6, child: Image(image: image, fit: BoxFit.contain)),
          ),
          Positioned(
            top: 12,
            left: 12,
            child: SafeArea(
              child: IconButton(
                tooltip: 'Cerrar',
                color: Colors.white,
                icon: const Icon(CustomIcons.close),
                onPressed: () => Navigator.of(dialogContext).pop(),
              ),
            ),
          ),
        ],
      ),
    ),
  );
}

/// Corregir lugar, fecha, número de factura y notas.
class _EditSheet extends ConsumerStatefulWidget {
  const _EditSheet({required this.purchase});

  final Purchase purchase;

  @override
  ConsumerState<_EditSheet> createState() => _EditSheetState();
}

class _EditSheetState extends ConsumerState<_EditSheet> {
  late final _supplier = TextEditingController(text: widget.purchase.supplier);
  late final _number = TextEditingController(text: widget.purchase.invoiceNumber);
  late final _note = TextEditingController(text: widget.purchase.note);
  late DateTime _date = widget.purchase.purchasedOn;
  var _saving = false;

  @override
  void dispose() {
    _supplier.dispose();
    _number.dispose();
    _note.dispose();
    super.dispose();
  }

  Future<void> _pickDate() async {
    final now = DateTime.now();
    final picked = await showDatePicker(
      context: context,
      initialDate: _date.isAfter(now) ? now : _date,
      firstDate: DateTime(1990),
      lastDate: now,
    );
    if (picked != null) setState(() => _date = picked);
  }

  Future<void> _save() async {
    if (_supplier.text.trim().isEmpty) {
      showToast(context, 'Escribe el lugar de compra.');
      return;
    }
    setState(() => _saving = true);
    try {
      await ref.read(linensRepositoryProvider).updatePurchase(
        widget.purchase.id,
        purchasedOn: _date,
        supplier: _supplier.text.trim(),
        invoiceNumber: _number.text.trim(),
        note: _note.text.trim(),
      );
      if (mounted) Navigator.of(context).pop(true);
    } on Object catch (e) {
      if (mounted) showToast(context, inventoryError(e));
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) => SheetScaffold(
    title: 'Corregir compra',
    child: SingleChildScrollView(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            'Si te equivocaste en cantidades o precios, anúlala y regístrala de nuevo.',
            style: CustomTypography.bodySmall,
          ),
          const SizedBox(height: 14),
          LabeledField(label: 'Lugar de compra', field: AppTextField(controller: _supplier)),
          const SizedBox(height: 14),
          LabeledField(
            label: 'Fecha de compra',
            field: PickerField(icon: CustomIcons.calendar, text: DateLabels.shortDate(_date), onTap: _pickDate),
          ),
          const SizedBox(height: 14),
          LabeledField(label: 'Número de factura', field: AppTextField(controller: _number)),
          const SizedBox(height: 14),
          LabeledField(label: 'Notas', field: AppTextField(controller: _note, maxLines: 3)),
          const SizedBox(height: 18),
          PrimaryButton(label: 'Guardar', isLoading: _saving, onPressed: _saving ? null : _save),
        ],
      ),
    ),
  );
}
