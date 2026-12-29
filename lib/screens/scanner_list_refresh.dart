import 'package:flutter/widgets.dart';

import '../services/category_scanner.dart';
import '../services/category_summary.dart';

mixin ScannerListRefresh<T extends StatefulWidget> on State<T> {
  CategoryScanner get scanner;

  CategoryId get category;

  void readLists();

  CategorySummary? _summary;
  bool isScanning = false;

  bool get _scanningNow {
    final progress = scanner.scanProgress.value;
    return progress != null && !progress.paused;
  }

  @override
  void initState() {
    super.initState();
    _summary = scanner.summaries.value[category];
    isScanning = _scanningNow;
    readLists();
    scanner.summaries.addListener(_onSummaries);
    scanner.scanProgress.addListener(_onProgress);
  }

  @override
  void dispose() {
    scanner.summaries.removeListener(_onSummaries);
    scanner.scanProgress.removeListener(_onProgress);
    super.dispose();
  }

  void _onSummaries() {
    final summary = scanner.summaries.value[category];
    if (summary == _summary) return;
    _summary = summary;
    if (mounted) setState(readLists);
  }

  void _onProgress() {
    final scanning = _scanningNow;
    if (scanning == isScanning || !mounted) return;
    setState(() {
      isScanning = scanning;
      readLists();
    });
  }
}
