import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import '../theme/app_theme.dart';

class AccelDataPoint {
  final DateTime timestamp;
  final double ax;
  final double ay;
  final double az;

  const AccelDataPoint({
    required this.timestamp,
    required this.ax,
    required this.ay,
    required this.az,
  });
}

class AccelerationChart extends StatelessWidget {
  final List<AccelDataPoint> history;

  const AccelerationChart({super.key, required this.history});

  List<FlSpot> _toSpots(double Function(AccelDataPoint) getter) {
    return history.asMap().entries.map((e) {
      return FlSpot(e.key.toDouble(), getter(e.value));
    }).toList();
  }

  @override
  Widget build(BuildContext context) {
    if (history.isEmpty) return const SizedBox();

    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        gradient: AppTheme.cardGradient,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppTheme.dividerColor),
        boxShadow: AppTheme.cardShadow,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(Icons.show_chart,
                  color: AppTheme.primaryCyan, size: 16),
              const SizedBox(width: 6),
              Text(
                'ACCELERATION HISTORY',
                style: GoogleFonts.spaceGrotesk(
                  fontSize: 11,
                  fontWeight: FontWeight.w600,
                  color: AppTheme.textSecondary,
                  letterSpacing: 1.5,
                ),
              ),
              const Spacer(),
              _Legend(color: AppTheme.primaryCyan, label: 'X'),
              const SizedBox(width: 10),
              _Legend(color: const Color(0xFF7C3AED), label: 'Y'),
              const SizedBox(width: 10),
              _Legend(color: AppTheme.accentGreen, label: 'Z'),
            ],
          ),
          const SizedBox(height: 16),
          SizedBox(
            height: 140,
            child: LineChart(
              LineChartData(
                gridData: FlGridData(
                  show: true,
                  horizontalInterval: 5,
                  getDrawingHorizontalLine: (_) => FlLine(
                    color: AppTheme.dividerColor,
                    strokeWidth: 1,
                  ),
                  drawVerticalLine: false,
                ),
                titlesData: FlTitlesData(
                  show: true,
                  leftTitles: AxisTitles(
                    sideTitles: SideTitles(
                      showTitles: true,
                      reservedSize: 32,
                      interval: 10,
                      getTitlesWidget: (v, _) => Text(
                        v.toInt().toString(),
                        style: GoogleFonts.spaceGrotesk(
                          fontSize: 9,
                          color: AppTheme.textMuted,
                        ),
                      ),
                    ),
                  ),
                  rightTitles: const AxisTitles(
                      sideTitles: SideTitles(showTitles: false)),
                  topTitles: const AxisTitles(
                      sideTitles: SideTitles(showTitles: false)),
                  bottomTitles: const AxisTitles(
                      sideTitles: SideTitles(showTitles: false)),
                ),
                borderData: FlBorderData(show: false),
                minY: -25,
                maxY: 25,
                lineBarsData: [
                  _lineBar(_toSpots((p) => p.ax), AppTheme.primaryCyan),
                  _lineBar(_toSpots((p) => p.ay),
                      const Color(0xFF7C3AED)),
                  _lineBar(_toSpots((p) => p.az), AppTheme.accentGreen),
                ],
                clipData: const FlClipData.all(),
              ),
              duration: const Duration(milliseconds: 100),
            ),
          ),
        ],
      ),
    );
  }

  LineChartBarData _lineBar(List<FlSpot> spots, Color color) {
    return LineChartBarData(
      spots: spots,
      isCurved: true,
      curveSmoothness: 0.3,
      color: color,
      barWidth: 1.5,
      isStrokeCapRound: true,
      dotData: const FlDotData(show: false),
      belowBarData: BarAreaData(
        show: true,
        color: color.withOpacity(0.06),
      ),
    );
  }
}

class _Legend extends StatelessWidget {
  final Color color;
  final String label;

  const _Legend({required this.color, required this.label});

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 14,
          height: 2,
          color: color,
        ),
        const SizedBox(width: 4),
        Text(
          label,
          style: GoogleFonts.spaceGrotesk(
            fontSize: 10,
            color: color,
            fontWeight: FontWeight.w700,
          ),
        ),
      ],
    );
  }
}
