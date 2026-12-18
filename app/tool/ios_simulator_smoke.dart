// Dedicated simulator-only entry point, separate from the delivery target.
// Launch with SIMCTL_CHILD_TREAZURE_QA=1 on a fresh QA simulator.
import 'dart:async';
import 'dart:io';

import 'package:flutter/foundation.dart' show debugPrintSynchronously;
import 'package:flutter/gestures.dart';
import 'package:material_ui/material_ui.dart';
import 'package:treazure/app/treazure_controller.dart';
import 'package:treazure/domain/ledger/ledger_rules.dart';
import 'package:treazure/main.dart' as app;

Future<void> main() async {
  if (!Platform.isIOS ||
      Platform.environment['SIMULATOR_UDID'] == null ||
      Platform.environment['TREAZURE_QA'] != '1') {
    throw StateError('Use an isolated iOS QA simulator');
  }
  WidgetsFlutterBinding.ensureInitialized();
  final c = await TreazureController.createDefault();
  await c.initialize(autoSync: false);
  if (Platform.environment['TREAZURE_REPLAY'] == '1') {
    if (!c.isGuest ||
        c.books.length != 1 ||
        c.currentBook?.name != '离线测试' ||
        c.activeTransactions.length != 2) {
      throw StateError('Expected the simulator smoke fixture');
    }
    runApp(app.TreazureApp(controller: c));
    await _wait(1800);
    final probe = _ForegroundExercise();
    WidgetsBinding.instance.addObserver(probe);
    await probe.run();
    return;
  }
  if (!c.isGuest || c.books.isNotEmpty) {
    throw StateError('This smoke test requires an empty guest workspace');
  }
  await c.createBook(
    name: '离线测试',
    defaultAccountName: '测试卡',
    initialBalanceMinorUnits: 500000,
    autoSync: false,
  );
  runApp(app.TreazureApp(controller: c));
  await _wait(1700);
  await _tap('nav_record_button');
  await _tap('tx_amount_keypad', label: '1');
  await _tap('tx_amount_keypad', label: '2');
  await _tap('tx_amount_keypad', label: '.');
  await _tap('tx_amount_keypad', label: '3');
  await _tap('tx_amount_keypad', label: '4');
  await _tap('tx_save_button');
  await _wait(700);
  final tx = c.activeTransactions.single;
  if (tx.amount != 1234 || tx.txType != TxType.expense) {
    throw StateError('Unexpected amount or type');
  }
  debugPrint('TZ_SIM saved 1234');
  await _tap('tx_row_title_${tx.id}');
  await _tap('tx_detail_edit_button');
  await _tap('tx_editor_close_button');
  await _tap('tx_detail_refund_button');
  await _tap('tx_save_button');
  await _wait(850);
  if (c.activeTransactions.length != 2 ||
      !c.transactionViewById(tx.id)!.isFullyRefunded) {
    throw StateError('Expected linked refund');
  }
  debugPrint('TZ_SIM refunded 1234');
  await _tap('detailBack');
  await _wait(500);
  await _tap('nav_tab_3');
  await _tap('nav_tab_0');
  await _tap('ledger_stats_button');
  await _wait(900);
  await _tap('stats_back_button');
  debugPrint('TZ_SIM done');
}

int _pointer = 0;
Future<void> _wait(int milliseconds) =>
    Future<void>.delayed(Duration(milliseconds: milliseconds));

Future<void> _tap(String id, {String? label}) async {
  RenderBox? box;
  void visit(Element el, {bool under = false}) {
    if (box != null) return;
    final w = el.widget;
    if (w is Offstage && w.offstage) return;
    final hit =
        under ||
        w.key == Key(id) ||
        (id == 'detailBack' && w is Tooltip && w.message == '返回');
    if (hit && (label == null || (w is Text && w.data == label))) {
      final obj = el.findRenderObject();
      if (obj is RenderBox && obj.attached && obj.hasSize) box = obj;
      return;
    }
    el.visitChildren((child) => visit(child, under: hit));
  }

  visit(WidgetsBinding.instance.rootElement!);
  if (box == null) throw StateError('Missing $id $label');
  final position = box!.localToGlobal(box!.size.center(Offset.zero));
  final pointer = ++_pointer;
  GestureBinding.instance.handlePointerEvent(
    PointerDownEvent(pointer: pointer, position: position),
  );
  await _wait(70);
  GestureBinding.instance.handlePointerEvent(
    PointerUpEvent(pointer: pointer, position: position),
  );
  await _wait(label == null ? 630 : 210);
}

// Optional simulator diagnostics only. The host observes residency separately.
class _ForegroundExercise extends WidgetsBindingObserver {
  int count = 0;
  bool running = false;

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.paused) {
      debugPrintSynchronously('TZ_SIM paused $count');
    }
    if (state == AppLifecycleState.resumed && !running) {
      debugPrintSynchronously('TZ_SIM resumed $count');
      unawaited(run());
    }
  }

  Future<void> run() async {
    running = true;
    final round = ++count;
    await _wait(850);
    await _tap('nav_tab_3');
    await _tap('nav_tab_0');
    await _tap('ledger_stats_button');
    await _tap('stats_back_button');
    await _tap('nav_record_button');
    await _tap('tx_amount_keypad', label: '1');
    await _tap('tx_amount_keypad', label: '2');
    await _tap('tx_editor_close_button');
    debugPrintSynchronously('TZ_SIM active $round');
    running = false;
  }
}
