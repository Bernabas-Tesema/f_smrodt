"""Incident analysis shared by the owner app and the admin console.

`build_incident_context` gathers what is actually known about an incident (the
incident itself, the vehicle's current state and recent history). Gemini reasons
over that context when GEMINI_API_KEY is set; otherwise, or if the call fails,
`rule_based_analysis` answers from the same facts. Rule-based answers are always
labelled as such (provider "smrod-rules") so nobody mistakes them for a model.
"""
from __future__ import annotations

from datetime import timedelta
import math
from typing import Any

import requests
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


def _haversine_km(lat1: float, lng1: float, lat2: float, lng2: float) -> float:
    r = 6371.0
    p1, p2 = math.radians(lat1), math.radians(lat2)
    dp = math.radians(lat2 - lat1)
    dl = math.radians(lng2 - lng1)
    a = math.sin(dp / 2) ** 2 + math.cos(p1) * math.cos(p2) * math.sin(dl / 2) ** 2
    return round(2 * r * math.atan2(math.sqrt(a), math.sqrt(1 - a)), 2)


def fetch_nearby_emergency_services(lat: float, lng: float, radius_m: int = 5000) -> dict[str, list[dict[str, Any]]]:
    """Fetches nearby hospitals, clinics, and police stations from the database (with phone numbers)."""
    try:
        from apps.emergencies.services import find_nearest_from_db
        db_res = find_nearest_from_db(lat, lng, limit=5)
        if db_res['hospitals'] or db_res['police_stations']:
            return db_res
    except Exception:
        pass

    query = (
        f'[out:json][timeout:4];('
        f'node["amenity"~"^(hospital|clinic|police)$"](around:{radius_m},{lat},{lng});'
        f'way["amenity"~"^(hospital|clinic|police)$"](around:{radius_m},{lat},{lng});'
        f');out center 25;'
    )
    hospitals: list[dict[str, Any]] = []
    police: list[dict[str, Any]] = []
    try:
        resp = requests.post(
            'https://overpass-api.de/api/interpreter',
            data={'data': query},
            headers={'User-Agent': 'SMROD-VSCU100/1.0'},
            timeout=3.5,
        )
        resp.raise_for_status()
        elements = resp.json().get('elements') or []
        seen: set[tuple[str, str]] = set()
        for el in elements:
            tags = el.get('tags') or {}
            amenity = tags.get('amenity')
            name = (tags.get('name') or '').strip()
            center = el.get('center') or {}
            plat = el.get('lat') if el.get('lat') is not None else center.get('lat')
            plng = el.get('lon') if el.get('lon') is not None else center.get('lon')
            if plat is None or plng is None or not amenity:
                continue
            kind = 'police' if amenity == 'police' else 'hospital'
            label_name = name or ('Police Station' if kind == 'police' else 'Hospital / Clinic')
            key = (kind, label_name.lower())
            if key in seen:
                continue
            seen.add(key)
            item = {
                'name': label_name,
                'distance_km': _haversine_km(lat, lng, float(plat), float(plng)),
                'lat': float(plat),
                'lng': float(plng),
            }
            (police if kind == 'police' else hospitals).append(item)
        hospitals.sort(key=lambda x: x['distance_km'])
        police.sort(key=lambda x: x['distance_km'])
    except Exception:
        pass
    return {'hospitals': hospitals[:3], 'police_stations': police[:3]}


def build_incident_context(incident) -> dict[str, Any]:
    """Facts about an incident, its vehicle and recent history (JSON-serialisable)."""
    now = timezone.now()
    v = incident.vehicle
    device = getattr(v, 'vscu_device', None) if v else None
    online_after = now - timedelta(seconds=getattr(settings, 'DEVICE_OFFLINE_AFTER_SECONDS', 300))
    owner_name = 'Vehicle Owner'
    if v is not None:
        profile = getattr(getattr(v, 'owner', None), 'profile', None)
        owner_name = (
            (v.owner_name or '').strip()
            or (getattr(profile, 'full_name', '') or '').strip()
            or 'Vehicle Owner'
        )
    ctx: dict[str, Any] = {
        'id': str(incident.id),
        'owner_name': owner_name,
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
    lat = incident.latitude if incident.latitude is not None else (v.last_latitude if v else None)
    lng = incident.longitude if incident.longitude is not None else (v.last_longitude if v else None)
    if lat is not None and lng is not None:
        ctx['nearby_emergency_services'] = fetch_nearby_emergency_services(float(lat), float(lng))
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
    owner_name = (ctx.get('owner_name') or 'Vehicle Owner').strip()
    summary = [f"Dear {owner_name}, {ctx['title']} occurred on {plate} {when}" + (f": {desc}." if desc else '.'),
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

    nearby = ctx.get('nearby_emergency_services') or {}
    hospitals = nearby.get('hospitals') or []
    police = nearby.get('police_stations') or []
    if hospitals:
        h = hospitals[0]
        steps.append(f"Nearest hospital: {h['name']} ({h['distance_km']} km away).")
    if police:
        p = police[0]
        steps.append(f"Nearest police station: {p['name']} ({p['distance_km']} km away).")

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


def rule_based_fleet_report(snapshot: dict[str, Any]) -> dict[str, Any]:
    """Deterministic admin fleet summary and report from live database metrics."""
    now_iso = snapshot.get('generated_at') or timezone.now().isoformat()
    v_total = snapshot.get('vehicles_total', 0)
    v_moving = snapshot.get('vehicles_moving', 0)
    v_immob = snapshot.get('vehicles_immobilized', 0)
    d_total = snapshot.get('devices_total', 0)
    d_online = snapshot.get('devices_online', 0)
    d_offline = max(0, d_total - d_online)
    open_inc = snapshot.get('open_incidents', 0)
    sos_open = snapshot.get('sos_open', 0)
    crit_open = snapshot.get('critical_open', 0)
    cmd_24h = snapshot.get('commands_24h', 0)
    recent_open = snapshot.get('recent_open_incidents') or []
    top_risk = snapshot.get('top_risk_vehicles') or []

    summary_parts = [
        f"Fleet status covers {v_total} vehicle(s) ({v_moving} moving, {v_immob} immobilized) "
        f"and {d_total} VSCU-100 device(s) ({d_online} online, {d_offline} offline).",
    ]
    if sos_open or crit_open:
        summary_parts.append(
            f"Immediate attention required: {sos_open} open SOS emergency alert(s) and "
            f"{crit_open} critical incident(s) out of {open_inc} total open incident(s)."
        )
    elif open_inc:
        summary_parts.append(f"There are {open_inc} open security incident(s) awaiting operator review.")
    else:
        summary_parts.append("No open security incidents or SOS emergencies are active right now.")

    findings: list[str] = [
        f"Devices: {d_online}/{d_total} VSCU-100 units online; {d_offline} offline.",
        f"Incidents: {open_inc} open ({sos_open} SOS, {crit_open} critical).",
        f"Remote commands (24h): {cmd_24h} command(s) issued.",
    ]
    if top_risk:
        top = top_risk[0]
        findings.append(
            f"Highest risk vehicle: {top.get('plate')} (score {top.get('score')}/100, {top.get('category')})."
        )
    for inc in recent_open[:3]:
        findings.append(
            f"Open {inc.get('event_type', '').replace('_', ' ')} on {inc.get('plate')} "
            f"(owner: {inc.get('owner_name') or 'Unassigned'}, severity: {inc.get('severity')})."
        )

    recommendations: list[str] = []
    if sos_open:
        recommendations.append("Prioritize open SOS emergencies: contact the vehicle owner and dispatch emergency services with live GPS coordinates.")
    if crit_open and not sos_open:
        recommendations.append("Triage critical incidents in the Incidents tab and run AI investigation on each.")
    if d_offline:
        recommendations.append(f"Inspect {d_offline} offline VSCU-100 device(s) for power loss, SIM/LTE coverage, or tampering.")
    if not recommendations:
        recommendations.append("Continue routine monitoring; fleet security and device connectivity are nominal.")

    return {
        'title': 'SMROD Fleet Security & Operations Report',
        'generated_at': now_iso,
        'provider': RULES_PROVIDER,
        'model_version': RULES_MODEL,
        'executive_summary': ' '.join(summary_parts),
        'key_findings': findings,
        'recommendations': recommendations,
        'metrics_snapshot': {
            'vehicles_total': v_total,
            'vehicles_moving': v_moving,
            'vehicles_immobilized': v_immob,
            'devices_total': d_total,
            'devices_online': d_online,
            'open_incidents': open_inc,
            'sos_open': sos_open,
            'critical_open': crit_open,
            'commands_24h': cmd_24h,
        },
    }


def build_vehicle_diagnostics_context(vehicle) -> dict[str, Any]:
    """Collects live vehicle telemetry, VSCU-100 hardware health, and recent alerts."""
    now = timezone.now()
    device = getattr(vehicle, 'vscu_device', None)
    online_after = now - timedelta(seconds=getattr(settings, 'DEVICE_OFFLINE_AFTER_SECONDS', 300))
    profile = getattr(getattr(vehicle, 'owner', None), 'profile', None)
    owner_name = (
        (vehicle.owner_name or '').strip()
        or (getattr(profile, 'full_name', '') or '').strip()
        or 'Vehicle Owner'
    )
    week_incidents = list(
        vehicle.security_incidents.filter(occurred_at__gte=now - timedelta(days=7))
        .order_by('-occurred_at')
        .values('event_type', 'severity', 'status', 'description')[:8]
    )
    return {
        'owner_name': owner_name,
        'plate': vehicle.plate_number,
        'vehicle_name': f'{vehicle.make} {vehicle.model}'.strip(),
        'battery_voltage': vehicle.battery_voltage,
        'engine_temp_c': vehicle.engine_temp_c,
        'fuel_level': vehicle.fuel_level,
        'tire_pressure_kpa': vehicle.tire_pressure_kpa,
        'odometer_km': vehicle.odometer_km,
        'current_speed_kmh': round(vehicle.current_speed or 0, 1),
        'engine_running': vehicle.engine_running,
        'is_immobilized': vehicle.is_immobilized,
        'security_status': vehicle.security_status,
        'device': {
            'serial': device.serial_number,
            'online': bool(device.last_ping_at and device.last_ping_at >= online_after),
            'battery_level': device.battery_level,
            'lte_signal_rssi': device.lte_signal_rssi,
            'gnss_satellites': device.gnss_satellites,
            'imu_status': device.imu_status,
            'mcu_temperature': device.mcu_temperature,
        } if device else None,
        'recent_incidents_7d': week_incidents,
    }


def rule_based_vehicle_diagnosis(ctx: dict[str, Any]) -> dict[str, Any]:
    """Diagnoses real mechanical, electrical, and VSCU-100 hardware problems."""
    owner_name = ctx.get('owner_name') or 'Vehicle Owner'
    plate = ctx.get('plate') or 'your vehicle'
    problems: list[str] = []
    steps: list[str] = []
    causes: list[str] = []

    volts = ctx.get('battery_voltage')
    if volts is not None:
        if volts < 11.8:
            problems.append(f'Critical battery discharge ({volts:.1f} V)')
            causes.append('Deeply discharged battery or failing alternator/charging circuit.')
            steps.append('Jump-start or charge the battery and test the alternator output.')
        elif volts < 12.2:
            problems.append(f'Weak battery voltage ({volts:.1f} V)')
            causes.append('Battery charge is low, likely from short trips or parasitic drain.')
            steps.append('Run the engine for 15-20 minutes or inspect battery terminals.')

    temp = ctx.get('engine_temp_c')
    if temp is not None:
        if temp >= 110:
            problems.append(f'Critical engine overheating ({temp:.0f} °C)')
            causes.append('Coolant leak, radiator fan failure, or stuck thermostat.')
            steps.append('Stop driving immediately, let the engine cool, and check coolant level.')
        elif temp >= 100:
            problems.append(f'High engine temperature ({temp:.0f} °C)')
            causes.append('Cooling system under heavy load or low coolant.')
            steps.append('Check coolant reservoir and radiator airflow before long trips.')

    fuel = ctx.get('fuel_level')
    if fuel is not None and fuel < 15:
        problems.append(f'Low fuel level ({fuel:.0f}%)')
        steps.append('Refuel soon to avoid stalling or fuel pump strain.')

    tire = ctx.get('tire_pressure_kpa')
    if tire is not None:
        if tire < 190:
            problems.append(f'Low tire pressure ({tire:.0f} kPa)')
            causes.append('Slow puncture or underinflated tire.')
            steps.append('Inspect tires for punctures and inflate to the recommended kPa.')
        elif tire > 270:
            problems.append(f'High tire pressure ({tire:.0f} kPa)')
            steps.append('Bleed excess air to match the manufacturer tire spec.')

    dev = ctx.get('device')
    if dev:
        if not dev.get('online'):
            problems.append(f"VSCU-100 unit ({dev.get('serial')}) is offline")
            causes.append('No 4G/LTE coverage, loose power connection, or unit fault.')
            steps.append('Check VSCU-100 power wiring and move the vehicle to open 4G coverage.')
        if (dev.get('mcu_temperature') or 0) > 75:
            problems.append(f"VSCU-100 MCU temperature elevated ({dev.get('mcu_temperature'):.0f} °C)")
            steps.append('Ensure the VSCU-100 module is not mounted near direct engine heat.')
        if dev.get('imu_status') not in (None, '', 'ok', 'normal', 'active'):
            problems.append(f"IMU sensor status: {dev.get('imu_status')}")
            steps.append('Run a diagnostics ping or recalibrate the VSCU-100 accelerometer.')

    health_status = 'critical' if any('Critical' in p for p in problems) else ('warning' if problems else 'healthy')
    if not problems:
        summary = f"Dear {owner_name}, all monitored systems on {plate} (battery, engine, fuel, tires, and VSCU-100) look healthy."
        root_cause = 'No mechanical, electrical, or telematics faults detected from current sensor readings.'
        steps = ['Keep routine maintenance up to date and monitor alerts in the app.']
    else:
        summary = (
            f"Dear {owner_name}, AI diagnostics detected {len(problems)} issue(s) on {plate}: "
            + '; '.join(problems) + '.'
        )
        root_cause = ' '.join(causes) if causes else 'One or more telemetry thresholds exceeded normal operating limits.'

    return {
        'provider': RULES_PROVIDER,
        'model_version': RULES_MODEL,
        'health_status': health_status,
        'detected_problems': problems,
        'executive_summary': summary,
        'root_cause_hypothesis': root_cause,
        'recommended_next_steps': steps,
        'confidence': None,
    }


def run_vehicle_diagnosis(vehicle) -> dict[str, Any]:
    """Runs AI vehicle problem diagnosis using active LLM provider or rule-based fallback."""
    import json
    from .services.intelligence_service import AIIntelligenceService

    ctx = build_vehicle_diagnostics_context(vehicle)
    res = rule_based_vehicle_diagnosis(ctx)
    provider = AIIntelligenceService.get_active_provider()
    if getattr(provider, 'api_key', None):
        prompt = (
            "You are the automotive diagnostics AI inside SMROD. Analyse the vehicle telemetry "
            "and VSCU-100 hardware health below to identify real mechanical, electrical, or sensor problems.\n"
            "Reply as JSON with keys:\n"
            '  "health_status": "healthy" | "warning" | "critical",\n'
            '  "detected_problems": list of short problem strings (empty list if healthy),\n'
            '  "executive_summary": 2-3 sentences starting with "Dear <owner_name>, ",\n'
            '  "root_cause_hypothesis": 1-2 sentences on the most likely cause,\n'
            '  "recommended_next_steps": 2-4 concrete maintenance/safety steps.\n\n'
            f"Vehicle:\n{json.dumps(ctx, default=str)}"
        )
        try:
            if hasattr(provider, '_chat_json'):
                data, tokens = provider._chat_json(prompt)
            elif hasattr(provider, '_generate_json'):
                data, tokens = provider._generate_json(prompt)
            else:
                data, tokens = None, 0
            if isinstance(data, dict) and data.get('executive_summary'):
                res['executive_summary'] = str(data['executive_summary'])
                if isinstance(data.get('detected_problems'), list):
                    res['detected_problems'] = [str(x) for x in data['detected_problems']][:8]
                if data.get('root_cause_hypothesis'):
                    res['root_cause_hypothesis'] = str(data['root_cause_hypothesis'])
                if isinstance(data.get('recommended_next_steps'), list) and data['recommended_next_steps']:
                    res['recommended_next_steps'] = [str(x) for x in data['recommended_next_steps']][:6]
                if data.get('health_status') in ('healthy', 'warning', 'critical'):
                    res['health_status'] = data['health_status']
                res['provider'] = getattr(provider, 'provider_id', 'ai')
                res['model_version'] = getattr(provider, 'model_name', 'ai')
                AIIntelligenceService.log_inference(
                    provider=res['provider'],
                    model=res['model_version'],
                    endpoint='vehicle_diagnose',
                    tokens_used=tokens,
                    latency_ms=0,
                    is_success=True,
                )
        except Exception:
            pass
    return res
