"""Incident analysis shared by the owner app and the admin console.

`build_incident_context` gathers what is actually known about an incident (the
incident itself, the vehicle's current state and recent history). Gemini reasons
over that context when GEMINI_API_KEY is set; otherwise, or if the call fails,
`rule_based_analysis` answers from the same facts. Rule-based answers are always
labelled as such (provider "smrod-rules") so nobody mistakes them for a model.
"""
from __future__ import annotations

from datetime import timedelta
from typing import Any

from django.conf import settings
from django.utils import timezone

RULES_PROVIDER = 'smrod-rules'
RULES_MODEL = 'smrod-rules-v1'
SPEED_GATE_KMH = 5

TITLES = {
    'unauthorized_movement': 'Unauthorized movement',
    'tampering': 'Tamper attempt',
    'power_loss': 'Power loss',
    'crash_detected': 'Crash detected',
    'geofence_breach': 'Geofence breach',
    'device_offline': 'Device offline',
    'sos_emergency': 'SOS emergency',
}


def build_incident_context(incident) -> dict[str, Any]:
    """Facts about an incident, its vehicle and recent history (JSON-serialisable)."""
    now = timezone.now()
    v = incident.vehicle
    device = getattr(v, 'vscu_device', None) if v else None
    online_after = now - timedelta(seconds=getattr(settings, 'DEVICE_OFFLINE_AFTER_SECONDS', 300))
    ctx: dict[str, Any] = {
        'id': str(incident.id),
        'event_type': incident.event_type,
        'title': TITLES.get(incident.event_type, incident.event_type.replace('_', ' ')),
        'severity': incident.severity,
        'status': incident.status,
        'risk_score': incident.risk_score,
        'description': incident.description,
        'occurred_at': incident.occurred_at.isoformat(),
        'minutes_ago': max(0, int((now - incident.occurred_at).total_seconds() // 60)),
        'location_name': incident.location_name or None,
        'latitude': incident.latitude,
        'longitude': incident.longitude,
        'telemetry_at_event': incident.telemetry_snapshot or {},
        'vehicle': None,
        'history': {},
    }
    if v is not None:
        ctx['vehicle'] = {
            'plate': v.plate_number,
            'name': f'{v.make} {v.model}'.strip(),
            'speed_kmh': round(v.current_speed or 0, 1),
            'is_moving': v.is_moving,
            'engine_running': v.engine_running,
            'is_immobilized': v.is_immobilized,
            'battery_voltage': v.battery_voltage,
            'fuel_level': v.fuel_level,
            'engine_temp_c': v.engine_temp_c,
            'tire_pressure_kpa': v.tire_pressure_kpa,
            'device_online': bool(device and device.last_ping_at and device.last_ping_at >= online_after),
            'last_report_minutes_ago': (
                int((now - v.last_telemetry_at).total_seconds() // 60) if v.last_telemetry_at else None),
        }
        week = v.security_incidents.filter(occurred_at__gte=now - timedelta(days=7))
        ctx['history'] = {
            'same_type_last_7_days': week.filter(event_type=incident.event_type).count(),
            'all_incidents_last_7_days': week.count(),
            'open_incidents': v.security_incidents.filter(
                status__in=['new', 'acknowledged', 'investigating']).count(),
        }
    return ctx


def _state_sentence(veh: dict) -> str:
    if veh['is_moving']:
        state = f"is moving at {veh['speed_kmh']:.0f} km/h"
    else:
        state = 'is parked'
    parts = [f"Right now the vehicle {state}"]
    parts.append('engine running' if veh['engine_running'] else 'engine off')
    if veh['is_immobilized']:
        parts.append('immobilizer engaged')
    if not veh['device_online']:
        parts.append('VSCU-100 offline')
    return ', '.join(parts) + '.'


def _immobilize_step(veh: dict | None) -> str:
    if veh and veh['is_immobilized']:
        return 'The immobilizer is already engaged – keep it on until the vehicle is recovered.'
    if veh and veh['speed_kmh'] > SPEED_GATE_KMH:
        return (f"Immobilize from Remote Control once the speed drops below {SPEED_GATE_KMH} km/h "
                f"(now {veh['speed_kmh']:.0f} km/h).")
    return 'If you did not authorise this, immobilize the engine from Remote Control.'


def rule_based_analysis(ctx: dict[str, Any]) -> dict[str, Any]:
    """Deterministic analysis from the incident facts. No model is involved."""
    t = ctx['event_type']
    veh = ctx.get('vehicle')
    hist = ctx.get('history') or {}
    snap = ctx.get('telemetry_at_event') or {}
    plate = veh['plate'] if veh else 'the vehicle'
    repeats = hist.get('same_type_last_7_days', 0)

    when = 'just now' if ctx['minutes_ago'] < 2 else (
        f"{ctx['minutes_ago']} min ago" if ctx['minutes_ago'] < 120
        else f"{ctx['minutes_ago'] // 60} h ago")
    desc = (ctx.get('description') or '').strip().rstrip('.')
    summary = [f"{ctx['title']} on {plate} {when}" + (f": {desc}." if desc else '.'),
               f"Severity {ctx['severity']}, risk {ctx['risk_score']}/100."]
    if veh:
        summary.append(_state_sentence(veh))
    if repeats > 1:
        summary.append(f"This is the {repeats}{'th' if repeats > 3 else ['', 'st', 'nd', 'rd'][repeats]} "
                       f"{ctx['title'].lower()} in the last 7 days.")

    steps: list[str] = []
    if t == 'geofence_breach':
        cause = ('The vehicle left a zone it is assigned to. Either someone you know is driving '
                 'outside the usual area, or the vehicle is being used without permission.')
        if repeats >= 3:
            cause += ' Repeated exits often mean the zone is smaller than the normal route.'
        steps = ['Check who has the vehicle and whether this trip was planned.',
                 'Follow it live on the Track tab.', _immobilize_step(veh)]
        if repeats >= 3:
            steps.append('If these trips are normal, make the geofence larger in Geofences.')
    elif t == 'unauthorized_movement':
        towing = veh and veh['is_moving'] and not veh['engine_running']
        cause = ('The vehicle is moving with the engine off, which points to towing or a roll-away.'
                 if towing else
                 'The vehicle moved while it should have been parked: unauthorised use, towing, '
                 'or a strong knock that shifted it.')
        steps = ['Confirm nobody you know is using the vehicle.',
                 'Track it live and note the direction of travel.',
                 _immobilize_step(veh),
                 'If it is stolen, call the police with the last location shown in the app.']
    elif t == 'tampering':
        cause = ('The VSCU-100 detected interference with the unit, its wiring or the OBD port – '
                 'often the first step of a theft attempt.')
        steps = ['Lock the doors and set off the horn and lights to deter anyone nearby.',
                 'Check the vehicle in person or ask someone nearby, without confronting anyone.',
                 _immobilize_step(veh)]
    elif t == 'power_loss':
        volts = (veh or {}).get('battery_voltage')
        if volts is not None and volts < 11.8:
            cause = f'The battery is deeply discharged ({volts:.1f} V); the car may not start.'
        elif volts is not None:
            cause = (f'Supply to the unit dropped but the battery reads {volts:.1f} V now – '
                     'a loose terminal, a disconnect, or a brief cranking dip.')
        else:
            cause = 'The supply to the VSCU-100 was interrupted (battery disconnect or wiring fault).'
        steps = ['Run the engine for 15–20 minutes or charge the battery.',
                 'Have the battery terminals and the unit wiring checked.',
                 'If nobody worked on the car, treat it as possible tampering.']
    elif t == 'crash_detected':
        g = snap.get('peak_g_force') or snap.get('g_force')
        cause = (f'The unit measured an impact of {float(g):.1f} g.' if g else
                 'The unit measured a sudden impact or deceleration.')
        steps = ['Call the driver and check that everyone is safe.',
                 'Press SOS in the app if anyone needs help.',
                 'Photograph the damage and keep this alert for insurance.']
    elif t == 'device_offline':
        cause = ('The VSCU-100 stopped reporting: no 4G coverage (parking garage, remote area), '
                 'its power was removed, or the unit has a fault.')
        if veh and veh['device_online']:
            cause += ' It is reporting again now.'
        steps = ['Check whether the vehicle is parked underground or in a dead zone.',
                 'If it stays offline with the car in coverage, treat it as possible tampering.',
                 'Contact SMROD support if the unit does not come back online.']
    elif t == 'sos_emergency':
        cause = 'SOS was triggered from the owner app.'
        steps = ['Call the driver right away.', 'Contact emergency services if you cannot reach them.',
                 'Share the live location from the Track tab with responders.']
    else:
        cause = 'The VSCU-100 reported an unusual event.'
        steps = ['Check the vehicle and review recent alerts.']

    return {
        'provider': RULES_PROVIDER,
        'model_version': RULES_MODEL,
        'executive_summary': ' '.join(summary),
        'root_cause_hypothesis': cause,
        'recommended_next_steps': steps,
        'confidence': None,
        'tokens_used': 0,
        'cost_usd': 0.0,
    }
