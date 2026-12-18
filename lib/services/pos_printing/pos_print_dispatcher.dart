import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:printing/printing.dart';
import 'package:stockall/components/alert_dialogues/printer_settings_dialog.dart';
import 'package:stockall/main.dart' show mainLocalLog, returnShopProvider;
import 'package:stockall/pages/report/components/export/report_roll_builder.dart'
    show RollLine, RollPaper, RollPaperInfo, renderRollEscPos;
import 'package:stockall/providers/pos_printer/device_service.dart';
import 'package:stockall/services/documents/document_model.dart';
import 'package:stockall/services/documents/document_sections.dart'
    show DocHeaderLayout;
import 'package:stockall/services/navigation_service.dart' show navigatorKey;
import 'package:stockall/services/pos_printing/pos_print_rules.dart';
import 'package:stockall/services/pos_printing/pos_printer_store.dart';
import 'package:stockall/services/pos_printing/pos_transports.dart';
import 'package:stockall/services/pos_printing/roll_document_escpos.dart';
import 'package:stockall/services/printing/escpos_builder.dart'
    show EscPosBuilder;
import 'package:stockall/services/printing/pdf_escpos_raster.dart';

// Prints a document on the roll printer.
//
// Web: the browser print dialog with the roll PDF (browsers can't reach
// printers directly).
// Native: straight to the printer saved on this device (Bluetooth,
// network, Windows spooler or CUPS). With none saved, the user picks one
// and it prints right away. If sending fails: Retry, Change printer, or
// Use system print (the roll PDF in the system dialog).
//
// rollPdf builds the roll PDF for a printType (1 = 58mm, 2 = 80mm), for
// web and the system print fallback.
Future<void> printRollDocument({
  required BuildContext context,
  required SalesDocument document,
  required DocFormat format,
  required Future<Uint8List> Function(int printerType) rollPdf,
  int? shopPrintType,
}) {
  return _dispatchRollPrint(
    context: context,
    rollPdf: rollPdf,
    shopPrintType: shopPrintType,
    buildChunks:
        (target) async =>
            buildRollEscPos(
              document,
              format,
              paper: target.paper,
              logo: rollLogoBands(
                document.shop.logo,
                target.paper,
                size: document.shop.logoSize,
                left: document.shop.layout == DocHeaderLayout.left,
              ),
              cut: target.cut,
              feedLines: DeviceService.isPos ? 5 : 4,
            ).build(),
  );
}

// A document built as RollLines (the booking and service record
// summaries). [lines] builds the content for the printer's paper width.
Future<void> printRollLines({
  required BuildContext context,
  required List<RollLine> Function(RollPaper paper) lines,
  required Future<Uint8List> Function(int printerType) rollPdf,
  int? shopPrintType,
}) {
  return _dispatchRollPrint(
    context: context,
    rollPdf: rollPdf,
    shopPrintType: shopPrintType,
    buildChunks:
        (target) async =>
            rollLinesEscPos(
              lines,
              paper: target.paper,
              cut: target.cut,
              feedLines: DeviceService.isPos ? 5 : 4,
            ).build(),
  );
}

// [feedLines]: blank lines at the end, at least what the reports feed
// for this paper. [cut]: the printer's cut setting.
EscPosBuilder rollLinesEscPos(
  List<RollLine> Function(RollPaper paper) lines, {
  required PosPaper paper,
  bool cut = false,
  int feedLines = 4,
}) {
  final rollPaper = paper == PosPaper.mm58 ? RollPaper.mm58 : RollPaper.mm80;
  final b = renderRollEscPos(lines(rollPaper), rollPaper);
  final more = feedLines - rollPaper.endFeed;
  if (more > 0) b.feed(more);
  if (cut) b.cut();
  return b;
}

Future<void> printRollPdfBytes({
  required BuildContext context,
  required Future<Uint8List> Function(int printerType) rollPdf,
  int? shopPrintType,
}) {
  return _dispatchRollPrint(
    context: context,
    rollPdf: rollPdf,
    shopPrintType: shopPrintType,
    buildChunks: (target) async {
      final bytes = await rollPdf(target.paper.printerType);
      return pdfToEscPosRaster(
        bytes,
        printerType: target.paper.printerType,
      );
    },
  );
}

Future<void> _dispatchRollPrint({
  required BuildContext context,
  required Future<Uint8List> Function(int printerType) rollPdf,
  required Future<List<Uint8List>> Function(PosPrinterConfig target)
  buildChunks,
  int? shopPrintType,
}) async {
  final platform = currentPosPlatform();
  if (platform == PosPlatform.web) {
    await _systemPrint(rollPdf, paperFromPrinterType(shopPrintType));
    return;
  }

  var printer = await PosPrinterStore.load();
  if (printer == null) {
    final windowsPrinter =
        platform == PosPlatform.windows
            ? returnShopProvider().getReceiptPrinter()
            : null;
    printer = seedPosPrinter(
      platform: platform,
      windowsPrinterName: windowsPrinter?.printerName,
      windowsPaperSize: windowsPrinter?.printerSize,
      shopPrintType: shopPrintType,
    );
    if (printer != null) await PosPrinterStore.save(printer);
  }

  var choosePrinter = false;
  while (true) {
    final route =
        choosePrinter ? const PosSetupRoute() : choosePosRoute(platform, printer);
    switch (route) {
      case PosSystemPrintRoute():
        await _systemPrint(rollPdf, initialPaper(printer, shopPrintType));
        return;

      case PosSetupRoute():
        if (!context.mounted) return;
        final saved = await showPrinterSettingsDialog(context);
        if (saved == null) return;
        printer = await PosPrinterStore.load();
        if (!saved.hasPrinter) {
          if (platform == PosPlatform.android || platform == PosPlatform.ios) {
            return;
          }
          await _systemPrint(rollPdf, saved.paper);
          return;
        }
        choosePrinter = false;
        continue; // Print on it straight away.

      case PosDirectRoute(printer: final target):
        try {
          final chunks = await buildChunks(target);
          await sendToPosPrinter(target, chunks);
          return;
        } catch (e, stackTrace) {
          await mainLocalLog('POS print failed on $target: $e\n$stackTrace');
          if (!context.mounted) return;
          final choice = await _askAfterFailure(
            context,
            target,
            e,
            failureChoices(platform),
          );
          switch (choice) {
            case PosFailureChoice.retry:
              continue;
            case PosFailureChoice.changePrinter:
              choosePrinter = true;
              continue;
            case PosFailureChoice.systemPrint:
              await _systemPrint(rollPdf, target.paper);
              return;
            case null:
              return;
          }
        }
    }
  }
}

// Change the saved printer, paper size or cut without printing. Returns
// the printer now saved (unchanged when the user cancels).
Future<PosPrinterConfig?> changePosPrinter(
  BuildContext context, {
  int? shopPrintType,
}) async {
  final platform = currentPosPlatform();
  if (platform == PosPlatform.web) return null;
  final current = await PosPrinterStore.load();
  if (!context.mounted) return current;
  final saved = await showPrinterSettingsDialog(context);
  if (saved == null) return current;
  return PosPrinterStore.load();
}

// The settings entry (Edit Receipt Template menu, mobile and desktop).
// Uses the app navigator, because the menu that calls it is gone by the
// time the dialog opens.
Future<void> openPosPrinterSettings() async {
  final context = navigatorKey.currentContext;
  if (context == null) return;
  final before = await PosPrinterStore.load();
  if (!context.mounted) return;
  final after = await changePosPrinter(
    context,
    shopPrintType: returnShopProvider().userShop()?.printType,
  );
  if (after == null || after == before || !context.mounted) return;
  ScaffoldMessenger.maybeOf(context)?.showSnackBar(
    SnackBar(
      content: Text('POS printer saved: ${after.name} (${after.paper.label})'),
      behavior: SnackBarBehavior.floating,
    ),
  );
}

Future<void> _systemPrint(
  Future<Uint8List> Function(int printerType) rollPdf,
  PosPaper paper,
) async {
  final bytes = await rollPdf(paper.printerType);
  await Printing.layoutPdf(onLayout: (_) async => bytes);
}

Future<PosFailureChoice?> _askAfterFailure(
  BuildContext context,
  PosPrinterConfig printer,
  Object error,
  List<PosFailureChoice> choices,
) {
  final message =
      error is PosSendException
          ? error.message
          : 'Could not print to ${printer.name}.';
  String label(PosFailureChoice choice) => switch (choice) {
    PosFailureChoice.retry => 'Retry',
    PosFailureChoice.changePrinter => 'Change printer',
    PosFailureChoice.systemPrint => 'Use system print',
  };
  return showDialog<PosFailureChoice>(
    context: context,
    builder:
        (dialogContext) => AlertDialog(
          backgroundColor: Colors.white,
          title: const Text(
            'Printer not reachable',
            style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
          ),
          content: Text(message),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop(),
              child: const Text('Cancel'),
            ),
            for (final choice in choices)
              TextButton(
                onPressed: () => Navigator.of(dialogContext).pop(choice),
                child: Text(label(choice)),
              ),
          ],
        ),
  );
}
