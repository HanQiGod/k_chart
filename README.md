# k_chart

一个基于 Flutter 的 K 线图示例工程，包含：

- `imp_trading_chart` 组件的多种用法演示
- 5 套高视觉风格的图表 Showcase
- 纯 `CustomPainter` 手写 K 线图（含指标与交互）

## 项目定位

本项目更偏向「图表能力展示 + 交互实验场」，适合以下场景：

- 快速验证 `imp_trading_chart` 在不同样式和数据规模下的表现
- 参考可落地的交易图表页面 UI 组织方式
- 学习手写 K 线渲染与指标计算（MA/BOLL/MACD/RSI）

## 功能总览

### 1) Quick Start（默认首页）

入口：`lib/main.dart`

- 启动后先进入 Quick Start 页面，开箱展示一个可运行的 `ImpChart`
- 页面内置示例 K 线数据生成逻辑（100 根）
- 一键跳转到完整示例导航页

### 2) Main Navigation（示例导航）

入口：`lib/main_navigation_screen.dart`

- 统一导航到 3 个主功能页：
- `Showcase Gallery`：5 套主题风格图表
- `Simulations`：组件内置风格 + 模拟数据联动演示
- `Handwritten Kline`：手写渲染版本

### 3) Simulations（图表仿真页）

入口：`lib/chart_example.dart`

- 四种数据量级/精度仿真模式：
- `Micro`（极小数值）
- `Standard`（常规交易范围）
- `Macro`（大数值范围）
- `Chaos`（混合量级）
- 每次切换模式自动生成 500 根 OHLC 数据
- 提供启动/暂停仿真、重置数据
- 顶部统计条展示样本数、当前价、最新高低价
- Tab 方式切换 4 种图表工厂风格：
- `ImpChart.trading`
- `ImpChart.simple`
- `ImpChart.compact`
- `ImpChart.minimal`

### 4) Showcase Gallery（视觉风格画廊）

入口：`lib/showcase_screen.dart`、`lib/showcase_charts.dart`

- 使用 `PageView` 展示 5 套完整主题图表设计：
- Neon Cyberpunk
- Glassmorphism
- Aurora Borealis
- Sunset Gradient
- Dark Professional Trading
- 每套主题都包含独立的色彩、边框、阴影、标签和图表参数配置
- 内置不同数据生成策略，模拟不同市场波动形态

### 5) Handwritten Kline（手写 K 线）

入口：`lib/handwritten_kline_screen.dart`

- 不依赖图表组件绘制主图，基于 `CustomPainter` 手工渲染
- 支持 K 线周期切换：`1m / 5m / 15m / 1h / 4h`
- 主图指标：
- MA5 / MA10 / MA20
- BOLL（可开关）
- 副图指标切换：
- VOL / MACD / RSI
- 交互能力：
- 长按十字光标
- 横向拖动 + 惯性滚动
- 双指缩放
- 双击复位
- 交叉线状态下显示 OHLC、涨跌幅、指标值等上下文信息
- 内置指标计算器：
- 均线
- 布林带
- MACD
- RSI

## 项目结构（核心文件）

```text
lib/
├── main.dart                       # 应用入口 + Quick Start 页面
├── main_navigation_screen.dart     # 主导航页
├── chart_example.dart              # 仿真模式 + 4 种工厂风格
├── showcase_screen.dart            # Showcase 轮播页
├── showcase_charts.dart            # 5 套主题图表实现
└── handwritten_kline_screen.dart   # 手写 K 线与指标绘制
```

## 依赖说明

`pubspec.yaml` 中核心依赖：

- `imp_trading_chart: ^0.1.2`：图表组件能力来源

## 快速运行

```bash
flutter pub get
flutter run
```

## 说明

- 当前数据均为本地随机生成，用于 UI/交互展示，不是实盘行情接入示例
- 工程已包含 Android / iOS 目录，可直接作为跨平台图表演示模板使用
