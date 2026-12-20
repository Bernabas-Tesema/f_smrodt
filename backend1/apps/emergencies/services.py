"""Emergency hospital lookup and automatic post-crash logging."""
from __future__ import annotations

import math
from typing import Any

from .models import EmergencyHospital, PostCrashLog

DEFAULT_FACILITIES = [
    ('Tikur Anbessa Specialized Hospital', 'hospital', '+251115511211', 9.0209, 38.7495, 'Churchill Ave, Addis Ababa'),
    ('St. Paul Hospital Millennium Medical College', 'hospital', '+251112750125', 9.0487, 38.7267, 'Swaziland St, Addis Ababa'),
    ('Zewditu Memorial Hospital', 'hospital', '+251115518085', 9.0199, 38.7586, 'Taitu St, Addis Ababa'),
    ('Yekatit 12 Hospital Medical College', 'hospital', '+251111553065', 9.0439, 38.7611, 'Sidist Kilo, Addis Ababa'),
    ('Myungsung Christian Medical Center (MCM)', 'hospital', '+251116295421', 9.0053, 38.8031, 'Gerji, Addis Ababa'),
    ('Bole Medhanialem Health Clinic', 'clinic', '+251116612345', 8.9970, 38.7890, 'Bole, Addis Ababa'),
    ('Addis Ababa Police Commission HQ', 'police', '991', 9.0265, 38.7524, 'Mexico Sq, Addis Ababa'),
    ('Bole Sub-City Police Station', 'police', '+251116614444', 8.9974, 38.7867, 'Bole, Addis Ababa'),
]


def haversine_km(lat1: float, lng1: float, lat2: float, lng2: float) -> float:
    r = 6371.0
    p1, p2 = math.radians(lat1), math.radians(lat2)
    dp = math.radians(lat2 - lat1)
    dl = math.radians(lng2 - lng1)
    a = math.sin(dp / 2) ** 2 + math.cos(p1) * math.cos(p2) * math.sin(dl / 2) ** 2
    return round(2 * r * math.atan2(math.sqrt(a), math.sqrt(1 - a)), 2)


def ensure_default_hospitals() -> None:
    if EmergencyHospital.objects.exists():
        return
    EmergencyHospital.objects.bulk_create([
        EmergencyHospital(
            name=name,
            facility_type=ftype,
            phone=phone,
            latitude=lat,
            longitude=lng,
            address=addr,
        )
        for name, ftype, phone, lat, lng, addr in DEFAULT_FACILITIES
    ])


def find_nearest_from_db(lat: float, lng: float, limit: int = 5) -> dict[str, list[dict[str, Any]]]:
    ensure_default_hospitals()
    hospitals: list[dict[str, Any]] = []
    police: list[dict[str, Any]] = []
    for fac in EmergencyHospital.objects.filter(is_active=True):
        dist = haversine_km(lat, lng, fac.latitude, fac.longitude)
        item = {
            'id': str(fac.id),
            'name': fac.name,
            'facility_type': fac.facility_type,
            'phone': fac.phone,
            'address': fac.address,
            'distance_km': dist,
            'lat': fac.latitude,
            'lng': fac.longitude,
        }
        if fac.facility_type == 'police':
            police.append(item)
        else:
            hospitals.append(item)
    hospitals.sort(key=lambda x: x['distance_km'])
    police.sort(key=lambda x: x['distance_km'])
    return {'hospitals': hospitals[:limit], 'police_stations': police[:limit]}


def record_post_crash_log(incident) -> PostCrashLog:
    """Registers a separate PostCrashLog with nearest hospital, phone, and SMS payload."""
    v = incident.vehicle
    lat = incident.latitude if incident.latitude is not None else (v.last_latitude if v else None)
    lng = incident.longitude if incident.longitude is not None else (v.last_longitude if v else None)
    hosp_name = ''
    hosp_phone = ''
    hosp_dist = None
    if lat is not None and lng is not None:
        nearby = find_nearest_from_db(float(lat), float(lng), limit=1)
        if nearby['hospitals']:
            h = nearby['hospitals'][0]
            hosp_name = h['name']
            hosp_phone = h['phone']
            hosp_dist = h['distance_km']

    plate = v.plate_number if v else 'Unknown'
    owner_name = (v.owner_name if v else '') or 'Vehicle Owner'
    owner_phone = (v.owner_phone if v else '') or 'N/A'
    loc_link = f'https://maps.google.com/?q={lat},{lng}' if (lat is not None and lng is not None) else 'Location unavailable'
    sms_body = (
        f"EMERGENCY {incident.event_type.replace('_', ' ').upper()}: "
        f"Vehicle {plate}, Owner {owner_name} ({owner_phone}). "
        f"Location: {loc_link}. {incident.description}"
    ).strip()

    return PostCrashLog.objects.create(
        incident=incident,
        vehicle=v,
        vehicle_plate=plate,
        device_serial=getattr(incident.device, 'serial_number', '') or '',
        owner_name=owner_name,
        owner_phone=owner_phone,
        event_type=incident.event_type,
        severity=incident.severity,
        latitude=lat,
        longitude=lng,
        location_name=incident.location_name or '',
        nearest_hospital_name=hosp_name,
        nearest_hospital_phone=hosp_phone,
        hospital_distance_km=hosp_dist,
        call_status='initiated' if hosp_phone else 'pending',
        sms_status='sent' if hosp_phone else 'pending',
        sms_message=sms_body,
        telemetry_snapshot=incident.telemetry_snapshot or {},
        notes=incident.description or '',
        occurred_at=incident.occurred_at,
    )
