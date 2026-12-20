import 'package:flutter/material.dart';

import '../app_state.dart';
import '../services/emergency_service.dart';
import '../theme/app_theme.dart';

/// High-visibility crash & critical incident alert card shown on dashboards.
/// Displays the nearest hospital and police station announced to, plus voice alarm controls.
class CrashAlertBanner extends StatelessWidget {
  const CrashAlertBanner({super.key, required this.dispatch});
  final CrashDispatch dispatch;

  @override
  Widget build(BuildContext context) {
    final s = AppState.instance;
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(18),
        gradient: LinearGradient(
          colors: [
            AppColors.red.withValues(alpha: 0.28),
            const Color(0xFF2B0E12).withValues(alpha: 0.92),
          ],
        ),
        border: Border.all(color: AppColors.red.withValues(alpha: 0.85), width: 1.5),
        boxShadow: [
          BoxShadow(
            color: AppColors.red.withValues(alpha: 0.3),
            blurRadius: 20,
            spreadRadius: 1,
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(Icons.warning_amber_rounded, color: AppColors.red, size: 26),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'EMERGENCY: ${dispatch.incidentTitle.toUpperCase()}',
                      style: const TextStyle(
                        color: Colors.white,
                        fontWeight: FontWeight.w800,
                        fontSize: 14,
                        letterSpacing: 0.4,
                      ),
                    ),
                    Text(
                      dispatch.sosSent
                          ? 'Voice alarm active · SOS & nearest responders notified'
                          : 'Voice alarm active · Nearest responders announced',
                      style: const TextStyle(color: Colors.white70, fontSize: 12),
                    ),
                  ],
                ),
              ),
              IconButton(
                tooltip: 'Mark as read',
                onPressed: s.dismissCrashBanner,
                icon: const Icon(Icons.close_rounded, color: Colors.white70, size: 20),
              ),
            ],
          ),
          const SizedBox(height: 12),
          _StationRow(
            icon: Icons.local_hospital_rounded,
            label: 'Nearest Hospital',
            station: dispatch.hospital,
          ),
          const SizedBox(height: 8),
          _StationRow(
            icon: Icons.local_police_rounded,
            label: 'Nearest Police Station',
            station: dispatch.police,
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(
                child: FilledButton.icon(
                  onPressed: s.callNearestHospital,
                  style: FilledButton.styleFrom(
                    backgroundColor: AppColors.red,
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(vertical: 8),
                  ),
                  icon: const Icon(Icons.call_rounded, size: 17),
                  label: Text('Call ${dispatch.hospital.phone}',
                      overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 12)),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: s.smsNearestHospital,
                  style: OutlinedButton.styleFrom(
                    foregroundColor: Colors.white,
                    side: BorderSide(color: Colors.white.withValues(alpha: 0.45)),
                    padding: const EdgeInsets.symmetric(vertical: 8),
                  ),
                  icon: const Icon(Icons.sms_rounded, size: 17),
                  label: const Text('SMS Location', style: TextStyle(fontSize: 12)),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: s.replayCrashAlarm,
                  style: OutlinedButton.styleFrom(
                    foregroundColor: Colors.white,
                    side: BorderSide(color: Colors.white.withValues(alpha: 0.45)),
                    padding: const EdgeInsets.symmetric(vertical: 8),
                  ),
                  icon: const Icon(Icons.volume_up_rounded, size: 18),
                  label: const Text('Voice Alarm', style: TextStyle(fontSize: 12)),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: s.silenceCrashAlarm,
                  style: OutlinedButton.styleFrom(
                    foregroundColor: Colors.white70,
                    side: BorderSide(color: Colors.white.withValues(alpha: 0.25)),
                    padding: const EdgeInsets.symmetric(vertical: 8),
                  ),
                  icon: const Icon(Icons.volume_off_rounded, size: 18),
                  label: const Text('Silence', style: TextStyle(fontSize: 12)),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: s.dismissCrashBanner,
                  style: OutlinedButton.styleFrom(
                    foregroundColor: AppColors.greenBright,
                    side: BorderSide(color: AppColors.greenBright.withValues(alpha: 0.55)),
                    padding: const EdgeInsets.symmetric(vertical: 8),
                  ),
                  icon: const Icon(Icons.check_rounded, size: 18),
                  label: const Text('Mark Read', style: TextStyle(fontSize: 12)),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _StationRow extends StatelessWidget {
  const _StationRow({
    required this.icon,
    required this.label,
    required this.station,
  });

  final IconData icon;
  final String label;
  final EmergencyStation station;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
      decoration: BoxDecoration(
        color: Colors.black.withValues(alpha: 0.28),
        borderRadius: BorderRadius.circular(10),
      ),
      child: Row(
        children: [
          Icon(icon, color: Colors.white, size: 20),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(label, style: const TextStyle(color: Colors.white60, fontSize: 11)),
                Text(
                  station.name,
                  style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w600, fontSize: 13),
                ),
              ],
            ),
          ),
          Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Text(
                '${station.distanceKm.toStringAsFixed(1)} km',
                style: const TextStyle(color: Colors.white70, fontSize: 11, fontWeight: FontWeight.w600),
              ),
              const Text(
                'Announced',
                style: TextStyle(color: AppColors.greenBright, fontSize: 10, fontWeight: FontWeight.w700),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
