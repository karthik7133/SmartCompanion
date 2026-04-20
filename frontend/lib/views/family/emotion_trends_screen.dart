import 'dart:developer';
import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:firebase_auth/firebase_auth.dart';
import '../../core/theme/app_theme.dart';
import '../../services/api_service.dart';

class EmotionTrendsScreen extends StatefulWidget {
  final String elderId;
  final String elderName;

  const EmotionTrendsScreen({
    super.key,
    required this.elderId,
    required this.elderName,
  });

  @override
  State<EmotionTrendsScreen> createState() => _EmotionTrendsScreenState();
}

class _EmotionTrendsScreenState extends State<EmotionTrendsScreen> {
  final _api = ApiService();
  List<Map<String, dynamic>> _daily = [];
  List<Map<String, dynamic>> _weeklySummaries = [];
  bool _loading = true;

  static const Map<String, Color> _emotionColors = {
    'Happy': Color(0xFF00E676),
    'Sad': Color(0xFF448AFF),
    'Stressed': Color(0xFFFF5252),
    'Neutral': Color(0xFFBDBDBD),
    'Emergency': Color(0xFFFF6D00),
  };

  static const Map<String, String> _emotionEmojis = {
    'Happy': '😊',
    'Sad': '😢',
    'Stressed': '😰',
    'Neutral': '😐',
    'Emergency': '🚨',
  };

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final idToken = await FirebaseAuth.instance.currentUser?.getIdToken() ?? 'DEV_BYPASS_${widget.elderId}';
      final daily = await _api.getEmotionTrends(widget.elderId, idToken);
      final weekly = await _api.getWeeklySummaries(widget.elderId, idToken);
      setState(() {
        _daily = daily;
        _weeklySummaries = weekly;
        _loading = false;
      });
    } catch (e) {
      log('EmotionTrendsScreen: load error: $e');
      setState(() => _loading = false);
    }
  }

  /// Totals for today's emotion breakdown (last entry in daily)
  Map<String, int> get _todayBreakdown {
    if (_daily.isEmpty) return {};
    final today = _daily.last;
    final result = <String, int>{};
    for (final e in ['Happy', 'Sad', 'Stressed', 'Neutral', 'Emergency']) {
      final v = (today[e] ?? 0) as int;
      if (v > 0) result[e] = v;
    }
    return result;
  }

  int get _todayTotal => _todayBreakdown.values.fold(0, (a, b) => a + b);

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppTheme.background,
      appBar: AppBar(
        backgroundColor: AppTheme.background,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_ios_rounded, color: AppTheme.textPrimary),
          onPressed: () => Navigator.pop(context),
        ),
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Emotion Trends', style: GoogleFonts.poppins(
              fontSize: 16, fontWeight: FontWeight.bold, color: AppTheme.textPrimary,
            )),
            Text(widget.elderName, style: GoogleFonts.poppins(
              fontSize: 11, color: AppTheme.primary,
            )),
          ],
        ),
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh_rounded, color: AppTheme.textSecondary),
            onPressed: () {
              setState(() => _loading = true);
              _load();
            },
          ),
        ],
      ),
      body: _loading
          ? Center(child: CircularProgressIndicator(color: AppTheme.primary))
          : RefreshIndicator(
              color: AppTheme.primary,
              onRefresh: () async {
                setState(() => _loading = true);
                await _load();
              },
              child: ListView(
                padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 8),
                children: [
                  // Today's Breakdown
                  _SectionHeader(title: "Today's Mood", icon: Icons.today_rounded),
                  const SizedBox(height: 12),
                  _todayTotal == 0
                      ? _EmptyCard(message: 'No mood data recorded today yet.')
                      : _TodayBreakdownCard(
                          breakdown: _todayBreakdown,
                          total: _todayTotal,
                          emotionColors: _emotionColors,
                          emotionEmojis: _emotionEmojis,
                        ),
                  const SizedBox(height: 28),

                  // 7-Day Bar Chart
                  _SectionHeader(title: '7-Day Trend', icon: Icons.bar_chart_rounded),
                  const SizedBox(height: 12),
                  _daily.isEmpty
                      ? _EmptyCard(message: 'Not enough data for trend chart.')
                      : _WeeklyBarChart(
                          daily: _daily,
                          emotionColors: _emotionColors,
                        ),
                  const SizedBox(height: 28),

                  // Weekly Summaries
                  _SectionHeader(title: 'Weekly Archives', icon: Icons.history_rounded),
                  const SizedBox(height: 12),
                  _weeklySummaries.isEmpty
                      ? _EmptyCard(message: 'Weekly summary will appear after 7 days of data.')
                      : Column(
                          children: _weeklySummaries
                              .map((s) => _WeeklySummaryCard(
                                    summary: s,
                                    emotionColors: _emotionColors,
                                    emotionEmojis: _emotionEmojis,
                                  ))
                              .toList(),
                        ),
                  const SizedBox(height: 40),
                ],
              ),
            ),
    );
  }
}

// ─── Section Header ───────────────────────────────────────────────────────────

class _SectionHeader extends StatelessWidget {
  final String title;
  final IconData icon;
  const _SectionHeader({required this.title, required this.icon});

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Container(
          padding: const EdgeInsets.all(6),
          decoration: BoxDecoration(
            color: AppTheme.primary.withOpacity(0.1),
            borderRadius: BorderRadius.circular(8),
          ),
          child: Icon(icon, color: AppTheme.primary, size: 18),
        ),
        const SizedBox(width: 10),
        Text(title, style: GoogleFonts.poppins(
          fontSize: 16, fontWeight: FontWeight.w700, color: AppTheme.textPrimary,
        )),
      ],
    );
  }
}

// ─── Empty Card ───────────────────────────────────────────────────────────────

class _EmptyCard extends StatelessWidget {
  final String message;
  const _EmptyCard({required this.message});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: AppTheme.cardDark,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: AppTheme.primary.withOpacity(0.1)),
      ),
      child: Center(
        child: Text(message, style: GoogleFonts.poppins(
          color: AppTheme.textSecondary, fontSize: 13,
        ), textAlign: TextAlign.center),
      ),
    );
  }
}

// ─── Today's Donut + Legend ──────────────────────────────────────────────────

class _TodayBreakdownCard extends StatelessWidget {
  final Map<String, int> breakdown;
  final int total;
  final Map<String, Color> emotionColors;
  final Map<String, String> emotionEmojis;

  const _TodayBreakdownCard({
    required this.breakdown,
    required this.total,
    required this.emotionColors,
    required this.emotionEmojis,
  });

  @override
  Widget build(BuildContext context) {
    final sections = breakdown.entries.map((e) {
      return PieChartSectionData(
        value: e.value.toDouble(),
        color: emotionColors[e.key] ?? Colors.grey,
        title: '${((e.value / total) * 100).round()}%',
        radius: 60,
        titleStyle: GoogleFonts.poppins(
          fontSize: 11, fontWeight: FontWeight.bold, color: Colors.white,
        ),
      );
    }).toList();

    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: AppTheme.cardDark,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: AppTheme.primary.withOpacity(0.1)),
      ),
      child: Column(
        children: [
          SizedBox(
            height: 180,
            child: PieChart(PieChartData(
              sections: sections,
              centerSpaceRadius: 40,
              sectionsSpace: 2,
            )),
          ),
          const SizedBox(height: 20),
          Wrap(
            spacing: 16,
            runSpacing: 10,
            alignment: WrapAlignment.center,
            children: breakdown.entries.map((e) {
              return Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    width: 10, height: 10,
                    decoration: BoxDecoration(
                      color: emotionColors[e.key] ?? Colors.grey,
                      shape: BoxShape.circle,
                    ),
                  ),
                  const SizedBox(width: 6),
                  Text(
                    '${emotionEmojis[e.key] ?? ''} ${e.key} (${e.value})',
                    style: GoogleFonts.poppins(
                      fontSize: 12, color: AppTheme.textSecondary,
                    ),
                  ),
                ],
              );
            }).toList(),
          ),
        ],
      ),
    );
  }
}

// ─── 7-Day Stacked-Style Bar Chart ───────────────────────────────────────────

class _WeeklyBarChart extends StatelessWidget {
  final List<Map<String, dynamic>> daily;
  final Map<String, Color> emotionColors;

  const _WeeklyBarChart({required this.daily, required this.emotionColors});

  @override
  Widget build(BuildContext context) {
    const emotions = ['Happy', 'Sad', 'Stressed', 'Neutral'];
    final groups = <BarChartGroupData>[];

    for (int i = 0; i < daily.length; i++) {
      final day = daily[i];
      final rods = <BarChartRodData>[];
      for (int j = 0; j < emotions.length; j++) {
        final emotion = emotions[j];
        final val = ((day[emotion] ?? 0) as num).toDouble();
        rods.add(BarChartRodData(
          toY: val,
          color: emotionColors[emotion]!.withOpacity(0.85),
          width: 8,
          borderRadius: BorderRadius.circular(4),
        ));
      }
      groups.add(BarChartGroupData(x: i, barRods: rods, barsSpace: 3));
    }

    return Container(
      padding: const EdgeInsets.fromLTRB(12, 20, 12, 12),
      decoration: BoxDecoration(
        color: AppTheme.cardDark,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: AppTheme.primary.withOpacity(0.1)),
      ),
      child: Column(
        children: [
          SizedBox(
            height: 200,
            child: BarChart(BarChartData(
              barGroups: groups,
              gridData: FlGridData(
                show: true,
                getDrawingHorizontalLine: (v) => FlLine(
                  color: AppTheme.primary.withOpacity(0.08),
                  strokeWidth: 1,
                ),
                drawVerticalLine: false,
              ),
              borderData: FlBorderData(show: false),
              titlesData: FlTitlesData(
                leftTitles: AxisTitles(
                  sideTitles: SideTitles(
                    showTitles: true,
                    reservedSize: 28,
                    getTitlesWidget: (val, meta) => Text(
                      val.toInt().toString(),
                      style: GoogleFonts.poppins(
                        fontSize: 10, color: AppTheme.textSecondary,
                      ),
                    ),
                  ),
                ),
                bottomTitles: AxisTitles(
                  sideTitles: SideTitles(
                    showTitles: true,
                    getTitlesWidget: (val, meta) {
                      final idx = val.toInt();
                      if (idx < 0 || idx >= daily.length) return const SizedBox.shrink();
                      final date = daily[idx]['date'] as String? ?? '';
                      final parts = date.split('-');
                      final label = parts.length == 3 ? '${parts[2]}/${parts[1]}' : date;
                      return Padding(
                        padding: const EdgeInsets.only(top: 6),
                        child: Text(label, style: GoogleFonts.poppins(
                          fontSize: 9, color: AppTheme.textSecondary,
                        )),
                      );
                    },
                  ),
                ),
                topTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
                rightTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
              ),
            )),
          ),
          const SizedBox(height: 12),
          Wrap(
            spacing: 14,
            runSpacing: 6,
            alignment: WrapAlignment.center,
            children: emotions.map((e) {
              return Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(width: 8, height: 8,
                      decoration: BoxDecoration(color: emotionColors[e], shape: BoxShape.circle)),
                  const SizedBox(width: 4),
                  Text(e, style: GoogleFonts.poppins(fontSize: 11, color: AppTheme.textSecondary)),
                ],
              );
            }).toList(),
          ),
        ],
      ),
    );
  }
}

// ─── Weekly Summary Card ──────────────────────────────────────────────────────

class _WeeklySummaryCard extends StatelessWidget {
  final Map<String, dynamic> summary;
  final Map<String, Color> emotionColors;
  final Map<String, String> emotionEmojis;

  const _WeeklySummaryCard({
    required this.summary,
    required this.emotionColors,
    required this.emotionEmojis,
  });

  String _formatDate(String? isoDate) {
    if (isoDate == null) return '';
    try {
      final dt = DateTime.parse(isoDate);
      return '${dt.day}/${dt.month}/${dt.year}';
    } catch (_) {
      return isoDate;
    }
  }

  @override
  Widget build(BuildContext context) {
    final dominant = summary['dominantEmotion'] ?? 'Neutral';
    final counts = summary['emotionCounts'] as Map<String, dynamic>? ?? {};
    final weekStart = _formatDate(summary['weekStart']);
    final weekEnd = _formatDate(summary['weekEnd']);

    return Container(
      margin: const EdgeInsets.only(bottom: 14),
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: AppTheme.cardDark,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: (emotionColors[dominant] ?? AppTheme.primary).withOpacity(0.2)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Text(emotionEmojis[dominant] ?? '📊', style: const TextStyle(fontSize: 28)),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('$weekStart — $weekEnd', style: GoogleFonts.poppins(
                      fontSize: 11, color: AppTheme.textSecondary,
                    )),
                    Text('Mostly $dominant', style: GoogleFonts.poppins(
                      fontSize: 15, fontWeight: FontWeight.bold,
                      color: emotionColors[dominant] ?? AppTheme.textPrimary,
                    )),
                  ],
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                decoration: BoxDecoration(
                  color: (emotionColors[dominant] ?? AppTheme.primary).withOpacity(0.1),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Text('${summary['totalMessages'] ?? 0} msgs',
                    style: GoogleFonts.poppins(
                      fontSize: 11, color: emotionColors[dominant] ?? AppTheme.primary,
                    )),
              ),
            ],
          ),
          const SizedBox(height: 14),
          Wrap(
            spacing: 10,
            runSpacing: 8,
            children: counts.entries.where((e) => (e.value as num) > 0).map((e) {
              return Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                decoration: BoxDecoration(
                  color: (emotionColors[e.key] ?? Colors.grey).withOpacity(0.1),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Text(
                  '${emotionEmojis[e.key] ?? ''} ${e.key}: ${e.value}',
                  style: GoogleFonts.poppins(
                    fontSize: 11,
                    color: emotionColors[e.key] ?? AppTheme.textSecondary,
                  ),
                ),
              );
            }).toList(),
          ),
        ],
      ),
    );
  }
}
