import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/physics.dart';

class KlineCandle {
  const KlineCandle({
    required this.time,
    required this.open,
    required this.high,
    required this.low,
    required this.close,
    required this.volume,
  });

  final DateTime time;
  final double open;
  final double high;
  final double low;
  final double close;
  final double volume;
}

enum KlineInterval { m1, m5, m15, h1, h4 }

extension KlineIntervalX on KlineInterval {
  String get label {
    switch (this) {
      case KlineInterval.m1:
        return '1m';
      case KlineInterval.m5:
        return '5m';
      case KlineInterval.m15:
        return '15m';
      case KlineInterval.h1:
        return '1h';
      case KlineInterval.h4:
        return '4h';
    }
  }

  Duration get duration {
    switch (this) {
      case KlineInterval.m1:
        return const Duration(minutes: 1);
      case KlineInterval.m5:
        return const Duration(minutes: 5);
      case KlineInterval.m15:
        return const Duration(minutes: 15);
      case KlineInterval.h1:
        return const Duration(hours: 1);
      case KlineInterval.h4:
        return const Duration(hours: 4);
    }
  }

  int get historyCount {
    switch (this) {
      case KlineInterval.m1:
        return 420;
      case KlineInterval.m5:
        return 360;
      case KlineInterval.m15:
        return 320;
      case KlineInterval.h1:
        return 260;
      case KlineInterval.h4:
        return 220;
    }
  }

  double get volatility {
    switch (this) {
      case KlineInterval.m1:
        return 0.004;
      case KlineInterval.m5:
        return 0.006;
      case KlineInterval.m15:
        return 0.008;
      case KlineInterval.h1:
        return 0.013;
      case KlineInterval.h4:
        return 0.02;
    }
  }
}

enum SubPanelIndicator { volume, macd, rsi }

extension SubPanelIndicatorX on SubPanelIndicator {
  String get label {
    switch (this) {
      case SubPanelIndicator.volume:
        return 'VOL';
      case SubPanelIndicator.macd:
        return 'MACD';
      case SubPanelIndicator.rsi:
        return 'RSI';
    }
  }
}

class HandwrittenKlineScreen extends StatefulWidget {
  const HandwrittenKlineScreen({super.key});

  @override
  State<HandwrittenKlineScreen> createState() => _HandwrittenKlineScreenState();
}

class _HandwrittenKlineScreenState extends State<HandwrittenKlineScreen>
    with SingleTickerProviderStateMixin {
  static const double _sidePadding = 12;
  static const int _minVisibleCount = 24;
  static const int _maxVisibleCount = 180;

  KlineInterval _interval = KlineInterval.m15;
  SubPanelIndicator _subPanelIndicator = SubPanelIndicator.volume;
  bool _showBoll = true;

  List<KlineCandle> _candles = const [];
  _IndicatorCache _indicatorCache = _IndicatorCache.empty;
  int _visibleCount = 60;
  int _zoomStartVisibleCount = 60;
  double _scrollOffset = 0;
  Offset? _crosshair;

  double _lastPlotWidth = 300;
  double _lastItemSpace = 5;
  late final AnimationController _inertiaController;

  @override
  void initState() {
    super.initState();
    _inertiaController = AnimationController.unbounded(vsync: this)
      ..addListener(_handleInertiaTick);
    _reloadData();
  }

  @override
  void dispose() {
    _inertiaController
      ..removeListener(_handleInertiaTick)
      ..dispose();
    super.dispose();
  }

  void _handleInertiaTick() {
    if (!_inertiaController.isAnimating) return;

    final next = _inertiaController.value.clamp(0.0, _maxOffset);
    final atStart = next <= 0 && _inertiaController.velocity < 0;
    final atEnd = next >= _maxOffset && _inertiaController.velocity > 0;

    if ((next - _scrollOffset).abs() > 0.0001) {
      setState(() {
        _scrollOffset = next;
      });
    }

    if (atStart || atEnd) {
      _inertiaController.stop();
    }
  }

  void _stopInertia() {
    if (_inertiaController.isAnimating) {
      _inertiaController.stop();
    }
  }

  void _startInertia(double barsPerSecond) {
    if (barsPerSecond.abs() < 0.8) return;
    _stopInertia();
    _inertiaController.value = _scrollOffset;
    final simulation = FrictionSimulation(0.16, _scrollOffset, barsPerSecond);
    _inertiaController.animateWith(simulation);
  }

  int _defaultVisibleCount(int total) {
    if (total <= 0) return 0;
    if (total < _minVisibleCount) return total;
    return math.min(60, total);
  }

  void _reloadData() {
    _stopInertia();
    final items = _generateDemoCandles(
      count: _interval.historyCount,
      interval: _interval.duration,
      volatility: _interval.volatility,
    );
    final cache = _IndicatorCalculator.build(items);
    setState(() {
      _candles = items;
      _indicatorCache = cache;
      _visibleCount = _defaultVisibleCount(items.length);
      _scrollOffset = 0;
      _crosshair = null;
    });
  }

  List<KlineCandle> _generateDemoCandles({
    required int count,
    required Duration interval,
    required double volatility,
  }) {
    final now = DateTime.now();
    final random = math.Random(20260305 + interval.inMinutes);
    final data = <KlineCandle>[];

    double price = 88000 + random.nextDouble() * 2000;

    for (int i = 0; i < count; i++) {
      final time = now.subtract(
        Duration(seconds: interval.inSeconds * (count - i)),
      );

      final seasonal = math.sin(i / 18) * (volatility * 0.45);
      final noise = (random.nextDouble() - 0.5) * volatility;
      final changeRate = seasonal + noise;

      final open = price;
      final close = (open * (1 + changeRate)).clamp(12000.0, 250000.0);
      final wickBase = open * (volatility * 1.2 + random.nextDouble() * 0.006);
      final high = math.max(open, close) + wickBase * random.nextDouble();
      final low = math.max(
        10000,
        math.min(open, close) - wickBase * random.nextDouble(),
      );
      final volume =
          (140 + random.nextDouble() * 400) *
          (1 + (close - open).abs() / open * 26);

      data.add(
        KlineCandle(
          time: time,
          open: open.toDouble(),
          high: high.toDouble(),
          low: low.toDouble(),
          close: close.toDouble(),
          volume: volume.toDouble(),
        ),
      );

      price = close.toDouble();
    }

    return data;
  }

  double get _maxOffset =>
      math.max(0, _candles.length - _visibleCount).toDouble();

  int get _startIndex {
    final raw = (_candles.length - _visibleCount - _scrollOffset).round();
    final maxStart = math.max(0, _candles.length - _visibleCount);
    return raw.clamp(0, maxStart);
  }

  void _onHorizontalDragStart(DragStartDetails details) {
    _stopInertia();
    if (_crosshair != null) {
      setState(() {
        _crosshair = null;
      });
    }
  }

  void _onHorizontalDragUpdate(DragUpdateDetails details) {
    if (_candles.isEmpty || _visibleCount <= 0) return;
    final itemSpace = (_lastPlotWidth / _visibleCount).clamp(1.0, 100.0);
    _lastItemSpace = itemSpace;

    setState(() {
      _scrollOffset += -details.delta.dx / itemSpace;
      _scrollOffset = _scrollOffset.clamp(0.0, _maxOffset);
    });
  }

  void _onHorizontalDragEnd(DragEndDetails details) {
    final pxPerSecond =
        details.primaryVelocity ?? details.velocity.pixelsPerSecond.dx;
    final barsPerSecond = -pxPerSecond / _lastItemSpace;
    _startInertia(barsPerSecond);
  }

  void _onScaleStart(ScaleStartDetails details) {
    _stopInertia();
    _zoomStartVisibleCount = _visibleCount;
  }

  void _onScaleUpdate(ScaleUpdateDetails details) {
    if (details.pointerCount < 2) return;
    if (_candles.isEmpty) return;

    final rawVisible = (_zoomStartVisibleCount / details.scale).round();
    final maxVisible = math.min(_maxVisibleCount, _candles.length);
    final nextVisible = rawVisible < _minVisibleCount
        ? _minVisibleCount
        : (rawVisible > maxVisible ? maxVisible : rawVisible);
    if (nextVisible == _visibleCount) return;

    setState(() {
      _visibleCount = nextVisible;
      _scrollOffset = _scrollOffset.clamp(0.0, _maxOffset);
      _crosshair = null;
    });
  }

  void _onDoubleTapReset() {
    if (_candles.isEmpty) return;
    _stopInertia();
    setState(() {
      _visibleCount = _defaultVisibleCount(_candles.length);
      _scrollOffset = 0;
      _crosshair = null;
    });
  }

  void _updateCrosshair(Offset? value) {
    setState(() {
      _crosshair = value;
    });
  }

  @override
  Widget build(BuildContext context) {
    final latest = _candles.isEmpty ? null : _candles.last;
    final previous = _candles.length > 1 ? _candles[_candles.length - 2] : null;
    final changeRate = (latest != null && previous != null)
        ? ((latest.close - previous.close) / previous.close) * 100
        : 0.0;
    final chartColor = changeRate >= 0
        ? const Color(0xFF11C99D)
        : const Color(0xFFF6465D);
    final dayHigh = _candles.isEmpty
        ? 0.0
        : _candles.map((e) => e.high).reduce(math.max);
    final dayLow = _candles.isEmpty
        ? 0.0
        : _candles.map((e) => e.low).reduce(math.min);

    return Scaffold(
      backgroundColor: const Color(0xFF0B111D),
      appBar: AppBar(
        backgroundColor: const Color(0xFF0B111D),
        elevation: 0,
        title: const Text(
          'BTC/USDT',
          style: TextStyle(fontWeight: FontWeight.w600),
        ),
      ),
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.symmetric(
            horizontal: _sidePadding,
            vertical: 6,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: const Color(0xFF121B2B),
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(
                    color: Colors.white.withValues(alpha: 0.08),
                  ),
                ),
                child: Column(
                  children: [
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: [
                        Text(
                          latest == null ? '--' : _formatPrice(latest.close),
                          style: TextStyle(
                            color: chartColor,
                            fontSize: 30,
                            fontWeight: FontWeight.w700,
                            letterSpacing: 0.4,
                          ),
                        ),
                        const SizedBox(width: 10),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 4,
                          ),
                          decoration: BoxDecoration(
                            color: chartColor.withValues(alpha: 0.18),
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: Text(
                            '${changeRate >= 0 ? '+' : ''}${changeRate.toStringAsFixed(2)}%',
                            style: TextStyle(
                              color: chartColor,
                              fontWeight: FontWeight.w600,
                              fontSize: 12,
                            ),
                          ),
                        ),
                        const Spacer(),
                        Text(
                          _interval.label,
                          style: TextStyle(
                            color: Colors.white.withValues(alpha: 0.72),
                            fontSize: 12,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    Row(
                      children: [
                        _StatCell(
                          label: '24H HIGH',
                          value: _formatPrice(dayHigh),
                        ),
                        const SizedBox(width: 18),
                        _StatCell(
                          label: '24H LOW',
                          value: _formatPrice(dayLow),
                        ),
                        const Spacer(),
                        _StatCell(
                          label: 'LAST VOL',
                          value: latest == null
                              ? '--'
                              : _formatVolume(latest.volume),
                          alignEnd: true,
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 10),
              SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: Row(
                  children: KlineInterval.values.map((value) {
                    final selected = value == _interval;
                    return Padding(
                      padding: const EdgeInsets.only(right: 8),
                      child: ChoiceChip(
                        selected: selected,
                        label: Text(value.label),
                        onSelected: (_) {
                          if (value == _interval) return;
                          setState(() {
                            _interval = value;
                          });
                          _reloadData();
                        },
                        selectedColor: const Color(0xFF2F4D79),
                        backgroundColor: const Color(0xFF151F32),
                        side: BorderSide(
                          color: selected
                              ? const Color(0xFF5D89C7)
                              : Colors.white.withValues(alpha: 0.12),
                        ),
                        labelStyle: TextStyle(
                          color: selected
                              ? Colors.white
                              : Colors.white.withValues(alpha: 0.8),
                          fontWeight: FontWeight.w500,
                        ),
                        visualDensity: const VisualDensity(
                          horizontal: -2,
                          vertical: -2,
                        ),
                      ),
                    );
                  }).toList(),
                ),
              ),
              const SizedBox(height: 8),
              SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: Row(
                  children: [
                    FilterChip(
                      label: const Text('BOLL'),
                      selected: _showBoll,
                      onSelected: (value) {
                        setState(() {
                          _showBoll = value;
                        });
                      },
                      selectedColor: const Color(0xFF294A73),
                      backgroundColor: const Color(0xFF151F32),
                      side: BorderSide(
                        color: _showBoll
                            ? const Color(0xFF6AA9FF)
                            : Colors.white.withValues(alpha: 0.12),
                      ),
                      labelStyle: TextStyle(
                        color: Colors.white.withValues(
                          alpha: _showBoll ? 1 : 0.8,
                        ),
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(width: 10),
                    ...SubPanelIndicator.values.map((item) {
                      final selected = _subPanelIndicator == item;
                      return Padding(
                        padding: const EdgeInsets.only(right: 8),
                        child: ChoiceChip(
                          label: Text(item.label),
                          selected: selected,
                          onSelected: (_) {
                            setState(() {
                              _subPanelIndicator = item;
                              _crosshair = null;
                            });
                          },
                          selectedColor: const Color(0xFF2F4D79),
                          backgroundColor: const Color(0xFF151F32),
                          side: BorderSide(
                            color: selected
                                ? const Color(0xFF7EC3FF)
                                : Colors.white.withValues(alpha: 0.12),
                          ),
                          labelStyle: TextStyle(
                            color: selected
                                ? Colors.white
                                : Colors.white.withValues(alpha: 0.8),
                            fontWeight: FontWeight.w600,
                          ),
                          visualDensity: const VisualDensity(
                            horizontal: -2,
                            vertical: -2,
                          ),
                        ),
                      );
                    }),
                  ],
                ),
              ),
              const SizedBox(height: 10),
              Expanded(
                child: LayoutBuilder(
                  builder: (context, constraints) {
                    final plotWidth =
                        (constraints.maxWidth - _KlinePainter.rightAxisWidth)
                            .clamp(40.0, constraints.maxWidth)
                            .toDouble();
                    _lastPlotWidth = plotWidth;
                    _lastItemSpace = (plotWidth / _visibleCount).clamp(
                      1.0,
                      100.0,
                    );

                    return Container(
                      decoration: BoxDecoration(
                        color: const Color(0xFF111827),
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(
                          color: Colors.white.withValues(alpha: 0.09),
                        ),
                      ),
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(14),
                        child: GestureDetector(
                          behavior: HitTestBehavior.opaque,
                          onHorizontalDragStart: _onHorizontalDragStart,
                          onHorizontalDragUpdate: _onHorizontalDragUpdate,
                          onHorizontalDragEnd: _onHorizontalDragEnd,
                          onScaleStart: _onScaleStart,
                          onScaleUpdate: _onScaleUpdate,
                          onLongPressStart: (details) =>
                              _updateCrosshair(details.localPosition),
                          onLongPressMoveUpdate: (details) =>
                              _updateCrosshair(details.localPosition),
                          onLongPressEnd: (_) => _updateCrosshair(null),
                          onDoubleTap: _onDoubleTapReset,
                          onTapUp: (_) => _updateCrosshair(null),
                          child: CustomPaint(
                            painter: _KlinePainter(
                              candles: _candles,
                              indicatorCache: _indicatorCache,
                              startIndex: _startIndex,
                              visibleCount: _visibleCount,
                              crosshair: _crosshair,
                              subPanelIndicator: _subPanelIndicator,
                              showBoll: _showBoll,
                            ),
                            size: Size.infinite,
                          ),
                        ),
                      ),
                    );
                  },
                ),
              ),
              const SizedBox(height: 8),
              Text(
                'Long press crosshair  |  Drag inertia  |  Pinch zoom  |  Double tap reset',
                style: TextStyle(
                  color: Colors.white.withValues(alpha: 0.42),
                  fontSize: 11,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  String _formatPrice(double value) {
    if (value <= 0) return '--';
    if (value >= 1000) return value.toStringAsFixed(2);
    if (value >= 1) return value.toStringAsFixed(4);
    return value.toStringAsFixed(6);
  }

  String _formatVolume(double value) {
    if (value >= 1000000000) {
      return '${(value / 1000000000).toStringAsFixed(2)}B';
    }
    if (value >= 1000000) {
      return '${(value / 1000000).toStringAsFixed(2)}M';
    }
    if (value >= 1000) {
      return '${(value / 1000).toStringAsFixed(2)}K';
    }
    return value.toStringAsFixed(2);
  }
}

class _StatCell extends StatelessWidget {
  const _StatCell({
    required this.label,
    required this.value,
    this.alignEnd = false,
  });

  final String label;
  final String value;
  final bool alignEnd;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: alignEnd
          ? CrossAxisAlignment.end
          : CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: TextStyle(
            color: Colors.white.withValues(alpha: 0.45),
            fontSize: 10,
            letterSpacing: 0.5,
          ),
        ),
        const SizedBox(height: 4),
        Text(
          value,
          style: const TextStyle(
            color: Colors.white,
            fontWeight: FontWeight.w600,
            fontSize: 13,
          ),
        ),
      ],
    );
  }
}

class _KlinePainter extends CustomPainter {
  _KlinePainter({
    required this.candles,
    required this.indicatorCache,
    required this.startIndex,
    required this.visibleCount,
    required this.crosshair,
    required this.subPanelIndicator,
    required this.showBoll,
  });

  static const double rightAxisWidth = 60;
  static const double topPadding = 20;
  static const double bottomPadding = 24;
  static const double panelGap = 12;
  static const double subPanelRatio = 0.26;
  static const int gridRows = 4;
  static const int gridCols = 4;

  final List<KlineCandle> candles;
  final _IndicatorCache indicatorCache;
  final int startIndex;
  final int visibleCount;
  final Offset? crosshair;
  final SubPanelIndicator subPanelIndicator;
  final bool showBoll;

  @override
  void paint(Canvas canvas, Size size) {
    final plotWidth = size.width - rightAxisWidth;
    if (plotWidth <= 0 || candles.isEmpty) {
      _drawEmptyState(canvas, size);
      return;
    }

    final endIndex = math.min(startIndex + visibleCount, candles.length);
    if (startIndex >= endIndex) {
      _drawEmptyState(canvas, size);
      return;
    }

    final visible = candles.sublist(startIndex, endIndex);
    final plotHeight = size.height - topPadding - bottomPadding;
    final subPanelHeight = plotHeight * subPanelRatio;
    final chartHeight = plotHeight - subPanelHeight - panelGap;

    if (chartHeight <= 0) {
      _drawEmptyState(canvas, size);
      return;
    }

    final chartRect = Rect.fromLTWH(0, topPadding, plotWidth, chartHeight);
    final subRect = Rect.fromLTWH(
      0,
      chartRect.bottom + panelGap,
      plotWidth,
      subPanelHeight,
    );

    final ma5 = indicatorCache.ma5;
    final ma10 = indicatorCache.ma10;
    final ma20 = indicatorCache.ma20;
    final bollValues = indicatorCache.boll;
    final macdValues = indicatorCache.macd;
    final rsiValues = indicatorCache.rsi;
    final cacheInvalid =
        ma5.length != candles.length ||
        ma10.length != candles.length ||
        ma20.length != candles.length ||
        bollValues.length != candles.length ||
        macdValues.length != candles.length ||
        rsiValues.length != candles.length;
    if (cacheInvalid) {
      _drawEmptyState(canvas, size);
      return;
    }

    double maxPrice = visible.map((e) => e.high).reduce(math.max);
    double minPrice = visible.map((e) => e.low).reduce(math.min);

    if (showBoll) {
      for (int i = startIndex; i < endIndex; i++) {
        final boll = bollValues[i];
        if (boll.upper != null) {
          maxPrice = math.max(maxPrice, boll.upper!);
        }
        if (boll.lower != null) {
          minPrice = math.min(minPrice, boll.lower!);
        }
      }
    }

    final rawRange = math.max(0.000001, maxPrice - minPrice);
    final padding = rawRange * 0.08;
    maxPrice += padding;
    minPrice -= padding;
    final priceRange = math.max(0.000001, maxPrice - minPrice);

    final itemSpace = plotWidth / visible.length;
    final candleWidth = (itemSpace * 0.66).clamp(2.0, 18.0);

    double priceToY(double price) {
      final ratio = (maxPrice - price) / priceRange;
      return chartRect.top + ratio * chartRect.height;
    }

    _drawGrid(canvas, chartRect, subRect, plotWidth);
    _drawPriceAxis(
      canvas,
      maxPrice: maxPrice,
      minPrice: minPrice,
      chartRect: chartRect,
      plotWidth: plotWidth,
    );
    _drawCandles(
      canvas,
      visible,
      itemSpace: itemSpace,
      candleWidth: candleWidth,
      priceToY: priceToY,
    );
    _drawMALines(
      canvas,
      startIndex: startIndex,
      endIndex: endIndex,
      itemSpace: itemSpace,
      priceToY: priceToY,
      ma5: ma5,
      ma10: ma10,
      ma20: ma20,
    );
    if (showBoll) {
      _drawBollLines(
        canvas,
        startIndex: startIndex,
        endIndex: endIndex,
        itemSpace: itemSpace,
        priceToY: priceToY,
        bollValues: bollValues,
      );
    }

    switch (subPanelIndicator) {
      case SubPanelIndicator.volume:
        _drawVolumePanel(
          canvas,
          visible: visible,
          subRect: subRect,
          itemSpace: itemSpace,
          candleWidth: candleWidth,
          plotWidth: plotWidth,
        );
        break;
      case SubPanelIndicator.macd:
        _drawMacdPanel(
          canvas,
          macdValues: macdValues,
          startIndex: startIndex,
          endIndex: endIndex,
          subRect: subRect,
          itemSpace: itemSpace,
          candleWidth: candleWidth,
          plotWidth: plotWidth,
        );
        break;
      case SubPanelIndicator.rsi:
        _drawRsiPanel(
          canvas,
          rsiValues: rsiValues,
          startIndex: startIndex,
          endIndex: endIndex,
          subRect: subRect,
          itemSpace: itemSpace,
          plotWidth: plotWidth,
        );
        break;
    }

    _drawTimeAxis(canvas, visible, plotWidth, subRect.bottom + 4);

    if (crosshair != null) {
      _drawCrosshair(
        canvas,
        touch: crosshair!,
        visible: visible,
        startIndex: startIndex,
        itemSpace: itemSpace,
        plotWidth: plotWidth,
        chartRect: chartRect,
        subRect: subRect,
        minPrice: minPrice,
        priceRange: priceRange,
        subPanelIndicator: subPanelIndicator,
        bollValues: bollValues,
        macdValues: macdValues,
        rsiValues: rsiValues,
      );
    }
  }

  void _drawGrid(
    Canvas canvas,
    Rect chartRect,
    Rect subRect,
    double plotWidth,
  ) {
    final gridPaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1
      ..color = const Color(0xFF7F8EA3).withValues(alpha: 0.13);

    for (int i = 0; i <= gridRows; i++) {
      final y = chartRect.top + chartRect.height * (i / gridRows);
      canvas.drawLine(Offset(0, y), Offset(plotWidth, y), gridPaint);
    }

    for (int i = 0; i <= gridCols; i++) {
      final x = plotWidth * (i / gridCols);
      canvas.drawLine(
        Offset(x, chartRect.top),
        Offset(x, subRect.bottom),
        gridPaint,
      );
    }

    canvas.drawLine(
      Offset(0, subRect.top - panelGap / 2),
      Offset(plotWidth, subRect.top - panelGap / 2),
      gridPaint..color = const Color(0xFF7F8EA3).withValues(alpha: 0.18),
    );
  }

  void _drawPriceAxis(
    Canvas canvas, {
    required double maxPrice,
    required double minPrice,
    required Rect chartRect,
    required double plotWidth,
  }) {
    for (int i = 0; i <= gridRows; i++) {
      final ratio = i / gridRows;
      final price = maxPrice - (maxPrice - minPrice) * ratio;
      final y = chartRect.top + chartRect.height * ratio;
      _drawText(
        canvas,
        text: _formatPrice(price),
        offset: Offset(plotWidth + 4, y - 7),
        style: TextStyle(
          color: Colors.white.withValues(alpha: 0.6),
          fontSize: 10,
        ),
      );
    }
  }

  void _drawCandles(
    Canvas canvas,
    List<KlineCandle> visible, {
    required double itemSpace,
    required double candleWidth,
    required double Function(double price) priceToY,
  }) {
    final wickPaint = Paint()..strokeWidth = 1.2;
    final bodyPaint = Paint()..style = PaintingStyle.fill;

    for (int i = 0; i < visible.length; i++) {
      final candle = visible[i];
      final x = (i + 0.5) * itemSpace;
      final highY = priceToY(candle.high);
      final lowY = priceToY(candle.low);
      final openY = priceToY(candle.open);
      final closeY = priceToY(candle.close);
      final bullish = candle.close >= candle.open;
      final color = bullish ? const Color(0xFF11C99D) : const Color(0xFFF6465D);

      wickPaint.color = color;
      canvas.drawLine(Offset(x, highY), Offset(x, lowY), wickPaint);

      final bodyTop = math.min(openY, closeY);
      final bodyBottom = math.max(openY, closeY);
      final bodyRect = Rect.fromLTWH(
        x - candleWidth / 2,
        bodyTop,
        candleWidth,
        math.max(1.2, bodyBottom - bodyTop),
      );
      bodyPaint.color = color;
      canvas.drawRect(bodyRect, bodyPaint);
    }
  }

  void _drawMALines(
    Canvas canvas, {
    required int startIndex,
    required int endIndex,
    required double itemSpace,
    required double Function(double price) priceToY,
    required List<double?> ma5,
    required List<double?> ma10,
    required List<double?> ma20,
  }) {
    final maConfigs = <(String label, Color color, List<double?> values)>[
      ('MA5', const Color(0xFFF5A524), ma5),
      ('MA10', const Color(0xFF3BA4FF), ma10),
      ('MA20', const Color(0xFF9CD85C), ma20),
    ];

    for (int line = 0; line < maConfigs.length; line++) {
      final color = maConfigs[line].$2;
      final values = maConfigs[line].$3;
      final paint = Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.2
        ..color = color;

      final path = Path();
      bool started = false;
      for (int i = startIndex; i < endIndex; i++) {
        final value = values[i];
        if (value == null) continue;
        final x = (i - startIndex + 0.5) * itemSpace;
        final y = priceToY(value);
        if (!started) {
          path.moveTo(x, y);
          started = true;
        } else {
          path.lineTo(x, y);
        }
      }

      if (started) {
        canvas.drawPath(path, paint);
      }

      _drawText(
        canvas,
        text: maConfigs[line].$1,
        offset: Offset(8 + line * 48, topPadding - 16),
        style: TextStyle(
          color: color,
          fontSize: 10,
          fontWeight: FontWeight.w600,
        ),
      );
    }
  }

  void _drawBollLines(
    Canvas canvas, {
    required int startIndex,
    required int endIndex,
    required double itemSpace,
    required double Function(double price) priceToY,
    required List<_BollValue> bollValues,
  }) {
    final upperPaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.1
      ..color = const Color(0xFFBB86FC);
    final midPaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.1
      ..color = const Color(0xFF00D9FF);
    final lowerPaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.1
      ..color = const Color(0xFFFFD166);

    final upperPath = Path();
    final midPath = Path();
    final lowerPath = Path();
    bool upperStarted = false;
    bool midStarted = false;
    bool lowerStarted = false;

    for (int i = startIndex; i < endIndex; i++) {
      final boll = bollValues[i];
      final x = (i - startIndex + 0.5) * itemSpace;
      if (boll.upper != null) {
        final y = priceToY(boll.upper!);
        if (!upperStarted) {
          upperPath.moveTo(x, y);
          upperStarted = true;
        } else {
          upperPath.lineTo(x, y);
        }
      }
      if (boll.middle != null) {
        final y = priceToY(boll.middle!);
        if (!midStarted) {
          midPath.moveTo(x, y);
          midStarted = true;
        } else {
          midPath.lineTo(x, y);
        }
      }
      if (boll.lower != null) {
        final y = priceToY(boll.lower!);
        if (!lowerStarted) {
          lowerPath.moveTo(x, y);
          lowerStarted = true;
        } else {
          lowerPath.lineTo(x, y);
        }
      }
    }

    if (upperStarted) canvas.drawPath(upperPath, upperPaint);
    if (midStarted) canvas.drawPath(midPath, midPaint);
    if (lowerStarted) canvas.drawPath(lowerPath, lowerPaint);

    _drawText(
      canvas,
      text: 'BOLL',
      offset: const Offset(152, topPadding - 16),
      style: const TextStyle(
        color: Color(0xFFBB86FC),
        fontSize: 10,
        fontWeight: FontWeight.w600,
      ),
    );
  }

  void _drawVolumePanel(
    Canvas canvas, {
    required List<KlineCandle> visible,
    required Rect subRect,
    required double itemSpace,
    required double candleWidth,
    required double plotWidth,
  }) {
    final maxVolume = math.max(
      1.0,
      visible.map((e) => e.volume).reduce(math.max) * 1.12,
    );
    final barPaint = Paint()..style = PaintingStyle.fill;

    double volumeToY(double volume) {
      final ratio = volume / maxVolume;
      return subRect.bottom - ratio * subRect.height;
    }

    for (int i = 0; i < visible.length; i++) {
      final candle = visible[i];
      final x = (i + 0.5) * itemSpace;
      final top = volumeToY(candle.volume);
      final color = candle.close >= candle.open
          ? const Color(0xFF11C99D)
          : const Color(0xFFF6465D);
      barPaint.color = color.withValues(alpha: 0.45);
      canvas.drawRect(
        Rect.fromLTWH(
          x - candleWidth / 2,
          top,
          candleWidth,
          math.max(1, subRect.bottom - top),
        ),
        barPaint,
      );
    }

    _drawText(
      canvas,
      text: 'VOL ${_formatCompact(visible.last.volume)}',
      offset: Offset(8, subRect.top + 4),
      style: TextStyle(
        color: Colors.white.withValues(alpha: 0.75),
        fontSize: 10,
        fontWeight: FontWeight.w600,
      ),
    );
    _drawText(
      canvas,
      text: _formatCompact(maxVolume),
      offset: Offset(plotWidth + 4, subRect.top - 6),
      style: TextStyle(
        color: Colors.white.withValues(alpha: 0.45),
        fontSize: 10,
      ),
    );
    _drawText(
      canvas,
      text: '0',
      offset: Offset(plotWidth + 4, subRect.bottom - 11),
      style: TextStyle(
        color: Colors.white.withValues(alpha: 0.45),
        fontSize: 10,
      ),
    );
  }

  void _drawMacdPanel(
    Canvas canvas, {
    required List<_MacdValue> macdValues,
    required int startIndex,
    required int endIndex,
    required Rect subRect,
    required double itemSpace,
    required double candleWidth,
    required double plotWidth,
  }) {
    double maxAbs = 0.000001;
    for (int i = startIndex; i < endIndex; i++) {
      final item = macdValues[i];
      maxAbs = math.max(maxAbs, item.hist.abs());
      maxAbs = math.max(maxAbs, item.dif.abs());
      maxAbs = math.max(maxAbs, item.dea.abs());
    }
    maxAbs *= 1.2;

    double macdToY(double value) {
      return subRect.center.dy - (value / maxAbs) * (subRect.height * 0.46);
    }

    final zeroY = macdToY(0);
    canvas.drawLine(
      Offset(0, zeroY),
      Offset(plotWidth, zeroY),
      Paint()..color = Colors.white.withValues(alpha: 0.22),
    );

    final barPaint = Paint()..style = PaintingStyle.fill;
    final difPaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.2
      ..color = const Color(0xFFF5A524);
    final deaPaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.2
      ..color = const Color(0xFF3BA4FF);

    final difPath = Path();
    final deaPath = Path();
    bool difStarted = false;
    bool deaStarted = false;

    for (int i = startIndex; i < endIndex; i++) {
      final item = macdValues[i];
      final local = i - startIndex;
      final x = (local + 0.5) * itemSpace;
      final histY = macdToY(item.hist);

      barPaint.color =
          (item.hist >= 0 ? const Color(0xFF11C99D) : const Color(0xFFF6465D))
              .withValues(alpha: 0.55);
      canvas.drawRect(
        Rect.fromLTWH(
          x - candleWidth / 2,
          math.min(histY, zeroY),
          candleWidth,
          math.max(1, (histY - zeroY).abs()),
        ),
        barPaint,
      );

      final difY = macdToY(item.dif);
      final deaY = macdToY(item.dea);
      if (!difStarted) {
        difPath.moveTo(x, difY);
        difStarted = true;
      } else {
        difPath.lineTo(x, difY);
      }
      if (!deaStarted) {
        deaPath.moveTo(x, deaY);
        deaStarted = true;
      } else {
        deaPath.lineTo(x, deaY);
      }
    }

    if (difStarted) canvas.drawPath(difPath, difPaint);
    if (deaStarted) canvas.drawPath(deaPath, deaPaint);

    final last = macdValues[endIndex - 1];
    _drawText(
      canvas,
      text:
          'MACD DIF ${_formatSigned(last.dif, 2)} DEA ${_formatSigned(last.dea, 2)} HIST ${_formatSigned(last.hist, 2)}',
      offset: Offset(8, subRect.top + 4),
      style: TextStyle(
        color: Colors.white.withValues(alpha: 0.75),
        fontSize: 10,
        fontWeight: FontWeight.w600,
      ),
    );
    _drawText(
      canvas,
      text: _formatSigned(maxAbs, 2),
      offset: Offset(plotWidth + 4, subRect.top - 6),
      style: TextStyle(
        color: Colors.white.withValues(alpha: 0.45),
        fontSize: 10,
      ),
    );
    _drawText(
      canvas,
      text: _formatSigned(-maxAbs, 2),
      offset: Offset(plotWidth + 4, subRect.bottom - 11),
      style: TextStyle(
        color: Colors.white.withValues(alpha: 0.45),
        fontSize: 10,
      ),
    );
  }

  void _drawRsiPanel(
    Canvas canvas, {
    required List<double?> rsiValues,
    required int startIndex,
    required int endIndex,
    required Rect subRect,
    required double itemSpace,
    required double plotWidth,
  }) {
    double rsiToY(double value) {
      final clamped = value.clamp(0, 100);
      return subRect.top + (1 - clamped / 100) * subRect.height;
    }

    final upperY = rsiToY(70);
    final lowerY = rsiToY(30);
    final guidePaint = Paint()..color = Colors.white.withValues(alpha: 0.22);
    _drawDashedLine(
      canvas,
      Offset(0, upperY),
      Offset(plotWidth, upperY),
      guidePaint,
      4,
      3,
    );
    _drawDashedLine(
      canvas,
      Offset(0, lowerY),
      Offset(plotWidth, lowerY),
      guidePaint,
      4,
      3,
    );

    final rsiPaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.4
      ..color = const Color(0xFFFFD166);
    final path = Path();
    bool started = false;

    for (int i = startIndex; i < endIndex; i++) {
      final rsi = rsiValues[i];
      if (rsi == null) continue;
      final x = (i - startIndex + 0.5) * itemSpace;
      final y = rsiToY(rsi);
      if (!started) {
        path.moveTo(x, y);
        started = true;
      } else {
        path.lineTo(x, y);
      }
    }
    if (started) {
      canvas.drawPath(path, rsiPaint);
    }

    final latest = rsiValues[endIndex - 1];
    _drawText(
      canvas,
      text: latest == null ? 'RSI14 --' : 'RSI14 ${latest.toStringAsFixed(2)}',
      offset: Offset(8, subRect.top + 4),
      style: TextStyle(
        color: Colors.white.withValues(alpha: 0.75),
        fontSize: 10,
        fontWeight: FontWeight.w600,
      ),
    );
    _drawText(
      canvas,
      text: '70',
      offset: Offset(plotWidth + 4, upperY - 6),
      style: TextStyle(
        color: Colors.white.withValues(alpha: 0.45),
        fontSize: 10,
      ),
    );
    _drawText(
      canvas,
      text: '30',
      offset: Offset(plotWidth + 4, lowerY - 6),
      style: TextStyle(
        color: Colors.white.withValues(alpha: 0.45),
        fontSize: 10,
      ),
    );
  }

  void _drawTimeAxis(
    Canvas canvas,
    List<KlineCandle> visible,
    double plotWidth,
    double y,
  ) {
    if (visible.isEmpty) return;
    final marks = [0.0, 0.5, 1.0];
    for (final mark in marks) {
      final index = ((visible.length - 1) * mark).round().clamp(
        0,
        visible.length - 1,
      );
      final x = plotWidth * mark;
      final time = visible[index].time;
      _drawText(
        canvas,
        text: _formatTime(time),
        offset: Offset((x - 26).clamp(0, plotWidth - 52), y),
        style: TextStyle(
          color: Colors.white.withValues(alpha: 0.5),
          fontSize: 10,
        ),
      );
    }
  }

  void _drawCrosshair(
    Canvas canvas, {
    required Offset touch,
    required List<KlineCandle> visible,
    required int startIndex,
    required double itemSpace,
    required double plotWidth,
    required Rect chartRect,
    required Rect subRect,
    required double minPrice,
    required double priceRange,
    required SubPanelIndicator subPanelIndicator,
    required List<_BollValue> bollValues,
    required List<_MacdValue> macdValues,
    required List<double?> rsiValues,
  }) {
    final clampedX = touch.dx.clamp(0.0, plotWidth);
    final clampedY = touch.dy.clamp(chartRect.top, subRect.bottom);
    final localIndex = (clampedX / itemSpace).floor().clamp(
      0,
      visible.length - 1,
    );
    final globalIndex = startIndex + localIndex;
    final snapX = (localIndex + 0.5) * itemSpace;
    final candle = visible[localIndex];
    final crossPaint = Paint()
      ..color = Colors.white.withValues(alpha: 0.45)
      ..strokeWidth = 1;

    _drawDashedLine(
      canvas,
      Offset(snapX, chartRect.top),
      Offset(snapX, subRect.bottom),
      crossPaint,
      4,
      3,
    );
    _drawDashedLine(
      canvas,
      Offset(0, clampedY),
      Offset(plotWidth, clampedY),
      crossPaint,
      4,
      3,
    );

    final yForPrice = clampedY.clamp(chartRect.top, chartRect.bottom);
    final priceAtY =
        minPrice +
        (1 - (yForPrice - chartRect.top) / chartRect.height) * priceRange;
    final priceTagRect = Rect.fromLTWH(
      plotWidth + 4,
      yForPrice - 10,
      rightAxisWidth - 8,
      20,
    );
    canvas.drawRRect(
      RRect.fromRectAndRadius(priceTagRect, const Radius.circular(4)),
      Paint()..color = const Color(0xFF1E2738),
    );
    _drawText(
      canvas,
      text: _formatPrice(priceAtY),
      offset: Offset(priceTagRect.left + 4, priceTagRect.top + 4),
      style: const TextStyle(color: Colors.white, fontSize: 10),
    );

    final timeTagRect = Rect.fromLTWH(
      (snapX - 36).clamp(0.0, plotWidth - 72),
      subRect.bottom + 2,
      72,
      18,
    );
    canvas.drawRRect(
      RRect.fromRectAndRadius(timeTagRect, const Radius.circular(4)),
      Paint()..color = const Color(0xFF1E2738),
    );
    _drawText(
      canvas,
      text: _formatTime(candle.time),
      offset: Offset(timeTagRect.left + 8, timeTagRect.top + 4),
      style: const TextStyle(color: Colors.white, fontSize: 10),
    );

    final changePercent = ((candle.close - candle.open) / candle.open) * 100;
    final infoColor = changePercent >= 0
        ? const Color(0xFF11C99D)
        : const Color(0xFFF6465D);
    _drawText(
      canvas,
      text:
          'O ${_formatPrice(candle.open)}  H ${_formatPrice(candle.high)}  L ${_formatPrice(candle.low)}  C ${_formatPrice(candle.close)}  ${_formatSigned(changePercent, 2)}%',
      offset: const Offset(8, 4),
      style: TextStyle(
        color: infoColor,
        fontSize: 10,
        fontWeight: FontWeight.w600,
      ),
    );

    String subInfo;
    switch (subPanelIndicator) {
      case SubPanelIndicator.volume:
        subInfo = 'VOL ${_formatCompact(candle.volume)}';
        break;
      case SubPanelIndicator.macd:
        final macd = macdValues[globalIndex];
        subInfo =
            'MACD ${_formatSigned(macd.hist, 2)}  DIF ${_formatSigned(macd.dif, 2)}  DEA ${_formatSigned(macd.dea, 2)}';
        break;
      case SubPanelIndicator.rsi:
        final rsi = rsiValues[globalIndex];
        subInfo = rsi == null ? 'RSI14 --' : 'RSI14 ${rsi.toStringAsFixed(2)}';
        break;
    }

    final boll = bollValues[globalIndex];
    if (boll.middle != null) {
      subInfo =
          '$subInfo  |  BOLL ${_formatPrice(boll.upper!)} / ${_formatPrice(boll.middle!)} / ${_formatPrice(boll.lower!)}';
    }

    _drawText(
      canvas,
      text: subInfo,
      offset: const Offset(8, 18),
      style: TextStyle(
        color: Colors.white.withValues(alpha: 0.78),
        fontSize: 9.8,
        fontWeight: FontWeight.w500,
      ),
    );

    final closeY =
        chartRect.top +
        (1 - (candle.close - minPrice) / priceRange) * chartRect.height;
    canvas.drawCircle(Offset(snapX, closeY), 2.6, Paint()..color = infoColor);
  }

  void _drawDashedLine(
    Canvas canvas,
    Offset start,
    Offset end,
    Paint paint,
    double dashWidth,
    double dashSpace,
  ) {
    final totalLength = (end - start).distance;
    if (totalLength <= 0) return;

    final direction = (end - start) / totalLength;
    double distance = 0;
    while (distance < totalLength) {
      final dashStart = start + direction * distance;
      final dashEnd =
          start + direction * math.min(distance + dashWidth, totalLength);
      canvas.drawLine(dashStart, dashEnd, paint);
      distance += dashWidth + dashSpace;
    }
  }

  void _drawText(
    Canvas canvas, {
    required String text,
    required Offset offset,
    required TextStyle style,
  }) {
    final textPainter = TextPainter(
      text: TextSpan(text: text, style: style),
      textDirection: TextDirection.ltr,
      maxLines: 1,
    )..layout();
    textPainter.paint(canvas, offset);
  }

  void _drawEmptyState(Canvas canvas, Size size) {
    _drawText(
      canvas,
      text: 'No data',
      offset: Offset(size.width / 2 - 20, size.height / 2 - 8),
      style: TextStyle(
        color: Colors.white.withValues(alpha: 0.45),
        fontSize: 14,
      ),
    );
  }

  String _formatPrice(double value) {
    if (value >= 1000) return value.toStringAsFixed(2);
    if (value >= 1) return value.toStringAsFixed(4);
    return value.toStringAsFixed(6);
  }

  String _formatSigned(double value, int digits) {
    final sign = value >= 0 ? '+' : '';
    return '$sign${value.toStringAsFixed(digits)}';
  }

  String _formatCompact(double value) {
    if (value >= 1000000000) {
      return '${(value / 1000000000).toStringAsFixed(2)}B';
    }
    if (value >= 1000000) return '${(value / 1000000).toStringAsFixed(2)}M';
    if (value >= 1000) return '${(value / 1000).toStringAsFixed(2)}K';
    return value.toStringAsFixed(2);
  }

  String _formatTime(DateTime time) {
    final m = _twoDigits(time.month);
    final d = _twoDigits(time.day);
    final h = _twoDigits(time.hour);
    final mm = _twoDigits(time.minute);
    return '$m-$d $h:$mm';
  }

  String _twoDigits(int v) => v < 10 ? '0$v' : '$v';

  @override
  bool shouldRepaint(covariant _KlinePainter oldDelegate) {
    return oldDelegate.candles != candles ||
        oldDelegate.indicatorCache != indicatorCache ||
        oldDelegate.startIndex != startIndex ||
        oldDelegate.visibleCount != visibleCount ||
        oldDelegate.crosshair != crosshair ||
        oldDelegate.showBoll != showBoll ||
        oldDelegate.subPanelIndicator != subPanelIndicator;
  }
}

class _IndicatorCache {
  const _IndicatorCache({
    required this.ma5,
    required this.ma10,
    required this.ma20,
    required this.boll,
    required this.macd,
    required this.rsi,
  });

  static const empty = _IndicatorCache(
    ma5: <double?>[],
    ma10: <double?>[],
    ma20: <double?>[],
    boll: <_BollValue>[],
    macd: <_MacdValue>[],
    rsi: <double?>[],
  );

  final List<double?> ma5;
  final List<double?> ma10;
  final List<double?> ma20;
  final List<_BollValue> boll;
  final List<_MacdValue> macd;
  final List<double?> rsi;
}

class _IndicatorCalculator {
  static _IndicatorCache build(List<KlineCandle> data) {
    if (data.isEmpty) return _IndicatorCache.empty;
    return _IndicatorCache(
      ma5: _buildMovingAverage(data, 5),
      ma10: _buildMovingAverage(data, 10),
      ma20: _buildMovingAverage(data, 20),
      boll: _buildBollValues(data, period: 20, multiplier: 2),
      macd: _buildMacdValues(data),
      rsi: _buildRsiValues(data, period: 14),
    );
  }

  static List<double?> _buildMovingAverage(List<KlineCandle> data, int period) {
    final output = List<double?>.filled(data.length, null);
    if (data.isEmpty || period <= 0) return output;

    double sum = 0;
    for (int i = 0; i < data.length; i++) {
      sum += data[i].close;
      if (i >= period) {
        sum -= data[i - period].close;
      }
      if (i >= period - 1) {
        output[i] = sum / period;
      }
    }
    return output;
  }

  static List<_BollValue> _buildBollValues(
    List<KlineCandle> data, {
    required int period,
    required double multiplier,
  }) {
    final output = List<_BollValue>.filled(data.length, const _BollValue());
    if (data.length < period || period <= 0) return output;

    double sum = 0;
    double sumSquares = 0;
    for (int i = 0; i < data.length; i++) {
      final close = data[i].close;
      sum += close;
      sumSquares += close * close;

      if (i >= period) {
        final old = data[i - period].close;
        sum -= old;
        sumSquares -= old * old;
      }

      if (i >= period - 1) {
        final mean = sum / period;
        final variance = math.max(0, sumSquares / period - mean * mean);
        final stdDev = math.sqrt(variance);
        output[i] = _BollValue(
          upper: mean + multiplier * stdDev,
          middle: mean,
          lower: mean - multiplier * stdDev,
        );
      }
    }
    return output;
  }

  static List<_MacdValue> _buildMacdValues(List<KlineCandle> data) {
    if (data.isEmpty) return const [];
    const short = 12;
    const long = 26;
    const signal = 9;

    final output = List<_MacdValue>.filled(
      data.length,
      const _MacdValue(dif: 0, dea: 0, hist: 0),
    );

    double emaShort = data.first.close;
    double emaLong = data.first.close;
    double dea = 0;
    for (int i = 0; i < data.length; i++) {
      final close = data[i].close;
      if (i > 0) {
        emaShort =
            emaShort * (short - 1) / (short + 1) + close * 2 / (short + 1);
        emaLong = emaLong * (long - 1) / (long + 1) + close * 2 / (long + 1);
      }
      final dif = emaShort - emaLong;
      dea = dea * (signal - 1) / (signal + 1) + dif * 2 / (signal + 1);
      final hist = (dif - dea) * 2;
      output[i] = _MacdValue(dif: dif, dea: dea, hist: hist);
    }
    return output;
  }

  static List<double?> _buildRsiValues(
    List<KlineCandle> data, {
    required int period,
  }) {
    final output = List<double?>.filled(data.length, null);
    if (data.length <= period || period <= 0) return output;

    double gainSum = 0;
    double lossSum = 0;
    for (int i = 1; i <= period; i++) {
      final diff = data[i].close - data[i - 1].close;
      if (diff >= 0) {
        gainSum += diff;
      } else {
        lossSum += -diff;
      }
    }

    double avgGain = gainSum / period;
    double avgLoss = lossSum / period;
    output[period] = _calculateRsi(avgGain, avgLoss);

    for (int i = period + 1; i < data.length; i++) {
      final diff = data[i].close - data[i - 1].close;
      final gain = diff > 0 ? diff : 0;
      final loss = diff < 0 ? -diff : 0;
      avgGain = (avgGain * (period - 1) + gain) / period;
      avgLoss = (avgLoss * (period - 1) + loss) / period;
      output[i] = _calculateRsi(avgGain, avgLoss);
    }
    return output;
  }

  static double _calculateRsi(double avgGain, double avgLoss) {
    if (avgLoss == 0) return 100;
    final rs = avgGain / avgLoss;
    return 100 - (100 / (1 + rs));
  }
}

class _BollValue {
  const _BollValue({this.upper, this.middle, this.lower});

  final double? upper;
  final double? middle;
  final double? lower;
}

class _MacdValue {
  const _MacdValue({required this.dif, required this.dea, required this.hist});

  final double dif;
  final double dea;
  final double hist;
}
