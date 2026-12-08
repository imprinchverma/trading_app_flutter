import 'package:flutter/material.dart';

import '../app/app_theme.dart';
import '../services/market_feed_service.dart';

/// Bottom sheet allowing the user to tune the mock feed tick rate or pause it.
class TickRateSheet extends StatelessWidget {
  const TickRateSheet({super.key, required this.marketFeed});

  final MarketFeedService marketFeed;

  static Future<void> show(BuildContext context, MarketFeedService feed) {
    return showModalBottomSheet<void>(
      context: context,
      backgroundColor: AppColors.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (_) => TickRateSheet(marketFeed: feed),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 12, 20, 28),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Center(
            child: Container(
              width: 36,
              height: 4,
              decoration: BoxDecoration(
                color: AppColors.border,
                borderRadius: BorderRadius.circular(2),
              ),
            ),
          ),
          const SizedBox(height: 16),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const Text(
                'Market Feed Controls',
                style: TextStyle(
                  color: AppColors.textPrimary,
                  fontSize: 18,
                  fontWeight: FontWeight.w700,
                ),
              ),
              ValueListenableBuilder<bool>(
                valueListenable: marketFeed.isPaused,
                builder: (context, paused, _) {
                  return TextButton.icon(
                    onPressed: marketFeed.togglePause,
                    icon: Icon(
                      paused ? Icons.play_arrow_rounded : Icons.pause_rounded,
                      size: 18,
                    ),
                    label: Text(paused ? 'Resume' : 'Pause'),
                  );
                },
              ),
            ],
          ),
          const SizedBox(height: 6),
          ValueListenableBuilder<double>(
            valueListenable: marketFeed.ticksPerSecondPerStock,
            builder: (context, rate, _) {
              final totalRate = (rate * 10).round();
              return Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        '${rate.toStringAsFixed(1)} ticks/sec per stock',
                        style: AppTheme.tabularNumberStyle.copyWith(
                          color: AppColors.accent,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      ValueListenableBuilder<int>(
                        valueListenable: marketFeed.measuredTicksPerSecond,
                        builder: (context, measured, _) {
                          return Text(
                            'Target: $totalRate/s  •  Actual: $measured/s',
                            style: AppTheme.tabularNumberStyle.copyWith(
                              color: AppColors.textSecondary,
                              fontSize: 12,
                            ),
                          );
                        },
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Slider(
                    value: rate,
                    min: 0.5,
                    max: 15.0,
                    divisions: 29,
                    label: '${rate.toStringAsFixed(1)}/s',
                    onChanged: marketFeed.setTickRate,
                  ),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      _PresetChip(
                        label: 'Slow (0.5/s)',
                        selected: (rate - 0.5).abs() < 0.05,
                        onTap: () => marketFeed.setTickRate(0.5),
                      ),
                      _PresetChip(
                        label: 'Normal (1/s)',
                        selected: (rate - 1.0).abs() < 0.05,
                        onTap: () => marketFeed.setTickRate(1.0),
                      ),
                      _PresetChip(
                        label: 'Fast (3/s)',
                        selected: (rate - 3.0).abs() < 0.05,
                        onTap: () => marketFeed.setTickRate(3.0),
                      ),
                      _PresetChip(
                        label: 'Stress (6/s • 60/s)',
                        selected: (rate - 6.0).abs() < 0.05,
                        onTap: () => marketFeed.setTickRate(6.0),
                      ),
                      _PresetChip(
                        label: 'Extreme (12/s • 120/s)',
                        selected: (rate - 12.0).abs() < 0.05,
                        onTap: () => marketFeed.setTickRate(12.0),
                      ),
                    ],
                  ),
                ],
              );
            },
          ),
          const SizedBox(height: 16),
          Align(
            alignment: Alignment.centerRight,
            child: OutlinedButton.icon(
              onPressed: () {
                marketFeed.resetPrices();
                Navigator.of(context).pop();
              },
              icon: const Icon(Icons.refresh_rounded, size: 16),
              label: const Text('Reset Prices to Day Open'),
            ),
          ),
        ],
      ),
    );
  }
}

class _PresetChip extends StatelessWidget {
  const _PresetChip({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return ChoiceChip(
      label: Text(label),
      selected: selected,
      onSelected: (_) => onTap(),
      selectedColor: AppColors.accent.withValues(alpha: 0.2),
      backgroundColor: AppColors.surfaceElevated,
      labelStyle: TextStyle(
        color: selected ? AppColors.accent : AppColors.textSecondary,
        fontSize: 12,
        fontWeight: FontWeight.w600,
      ),
      side: BorderSide(
        color: selected ? AppColors.accent : AppColors.border,
      ),
    );
  }
}
