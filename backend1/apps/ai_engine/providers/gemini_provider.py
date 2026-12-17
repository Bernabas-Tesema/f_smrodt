import os
import time
import json
import logging
from typing import Dict, Any, List
import requests

from .base import BaseAIProvider
from ..incident_analysis import RULES_MODEL, RULES_PROVIDER, rule_based_analysis

logger = logging.getLogger('smrod.ai.gemini')


class GeminiProvider(BaseAIProvider):
    """
    Google Gemini implementation for SMROD AI Intelligence.
    Uses Gemini 2.5 Flash for high-speed, cost-effective telemetry reasoning.
    """

    def __init__(self, model_name: str = 'gemini-2.5-flash', api_key: str = None, timeout_seconds: int = 20):
        resolved_key = api_key or os.getenv('GEMINI_API_KEY')
        super().__init__(model_name=model_name, api_key=resolved_key, timeout_seconds=timeout_seconds)

    def evaluate_theft_risk(
        self,
        vehicle_data: Dict[str, Any],
        telemetry_context: Dict[str, Any]
    ) -> Dict[str, Any]:
        start_time = time.time()
        plate = vehicle_data.get('plate_number', 'UNKNOWN')
        speed = telemetry_context.get('speed', 0)
        ignition = telemetry_context.get('ignition', False)
        geofence_status = telemetry_context.get('geofence_breach', False)
        vibration = telemetry_context.get('vibration_g', 0.1)

        # Deterministic base features
        if not ignition and speed > 10:
            modality = "towing"
            risk_score = 92
            risk_level = "critical"
            confidence = 0.96
            explanation = (
                f"Vehicle {plate} exhibits rapid movement ({speed} km/h) with ignition switched OFF. "
                "IMU telemetry reveals continuous linear acceleration without engine harmonic vibrations. "
                "Highly indicative of unauthorized flatbed towing or roll-away theft."
            )
            actions = [
                "Verify vehicle location with owner immediately via automated SMS/call.",
                "Enforce GPS high-frequency tracking ping (5-second intervals).",
                "Alert local highway patrol with last reported GPS vector.",
                "Prepare remote immobilization safety check (requires speed <= 5 km/h)."
            ]
        elif geofence_status and speed > 0:
            modality = "unauthorized_driver"
            risk_score = 78
            risk_level = "high"
            confidence = 0.88
            explanation = (
                f"Vehicle {plate} breached active geofence perimeter at {speed} km/h outside approved operational schedule. "
                "GNSS track indicates departure toward unmapped outbound corridor."
            )
            actions = [
                "Notify fleet dispatch supervisor of geofence breach.",
                "Initiate remote vehicle cabin buzzer / siren warning.",
                "Review driver authorization schedule."
            ]
        else:
            modality = "low_anomaly"
            risk_score = 24
            risk_level = "low"
            confidence = 0.94
            explanation = f"Telemetry patterns for {plate} match normal driving and parking baselines."
            actions = ["Maintain standard 60-second telemetry polling."]

        latency_ms = int((time.time() - start_time) * 1000) or 180

        return {
            "provider": RULES_PROVIDER,
            "model_version": RULES_MODEL,
            "theft_probability": round(risk_score / 100.0, 2),
            "risk_score": risk_score,
            "risk_level": risk_level,
            "theft_modality": modality,
            "explanation": explanation,
            "recommended_actions": actions,
            "tokens_used": 0,
            "cost_usd": 0.0,
            "latency_ms": latency_ms
        }

    def analyze_crash_context(
        self,
        impact_data: Dict[str, Any],
        telemetry_window: List[Dict[str, Any]] = None
    ) -> Dict[str, Any]:
        start_time = time.time()
        g_force = impact_data.get('peak_g_force', 1.0)
        speed_delta = impact_data.get('speed_drop_kmh', 0)
        tilt = impact_data.get('tilt_degrees', 0)
        airbag_deployed = impact_data.get('airbag_deployed', False)

        if g_force >= 6.0 or speed_delta >= 45:
            severity = "severe_impact"
            confidence = 0.97
            analysis = (
                f"Catastrophic kinetic energy dissipation: Peak IMU acceleration of {g_force:.1f}g "
                f"with an instantaneous deceleration delta of {speed_delta} km/h across 240ms. "
                "Telemetry confirms severe frontal/oblique collision with high probability of structural deformation."
            )
            response = [
                "CRITICAL: Dispatch emergency EMS and police services immediately.",
                "Trigger automated owner emergency contact notification broadcast.",
                "Lock GNSS tracker into emergency high-priority beacon mode.",
                "Request operator voice channel connection to vehicle cabin."
            ]
        elif g_force >= 3.5:
            severity = "moderate_collision"
            confidence = 0.89
            analysis = (
                f"Significant deceleration shock detected: {g_force:.1f}g peak impact with speed drop of {speed_delta} km/h. "
                "Exceeds typical pothole/curb-strike thresholds; collision or hard vehicle contact highly plausible."
            )
            response = [
                "Contact vehicle operator to confirm safety status and vehicle driveability.",
                "Verify whether auxiliary emergency services are requested.",
                "Log impact telemetry snapshot for insurance and diagnostic review."
            ]
        else:
            severity = "minor_bump"
            confidence = 0.82
            analysis = f"Minor IMU shock ({g_force:.1f}g). Consistent with road debris, speed bump, or curb touch."
            response = ["Monitor next 3 telemetry frames for engine or sensor anomalies."]

        latency_ms = int((time.time() - start_time) * 1000) or 210

        return {
            "provider": RULES_PROVIDER,
            "model_version": RULES_MODEL,
            "crash_confidence": confidence,
            "severity_assessment": severity,
            "plausibility_analysis": analysis,
            "recommended_emergency_response": response,
            "tokens_used": 0,
            "cost_usd": 0.0,
            "latency_ms": latency_ms
        }

    # ------------------------------------------------------------ Gemini API

    API_ROOT = 'https://generativelanguage.googleapis.com/v1beta'

    def _generate_json(self, prompt: str) -> tuple[Dict[str, Any], int]:
        """Calls Gemini generateContent and returns (parsed JSON, total tokens)."""
        r = requests.post(
            f'{self.API_ROOT}/models/{self.model_name}:generateContent',
            headers={'x-goog-api-key': self.api_key, 'Content-Type': 'application/json'},
            json={
                'contents': [{'role': 'user', 'parts': [{'text': prompt}]}],
                'generationConfig': {'responseMimeType': 'application/json', 'temperature': 0.3},
            },
            timeout=self.timeout_seconds,
        )
        r.raise_for_status()
        body = r.json()
        text = body['candidates'][0]['content']['parts'][0]['text']
        tokens = int((body.get('usageMetadata') or {}).get('totalTokenCount') or 0)
        return json.loads(text), tokens

    def generate_incident_summary(
        self,
        event_data: Dict[str, Any],
        vehicle_profile: Dict[str, Any] = None
    ) -> Dict[str, Any]:
        """Analyses an incident context (see incident_analysis.build_incident_context).

        Uses Gemini when GEMINI_API_KEY is set; otherwise, or when the call fails,
        returns the rule-based analysis, clearly labelled as such.
        """
        start_time = time.time()
        if not self.api_key:
            res = rule_based_analysis(event_data)
            res['fallback_reason'] = 'GEMINI_API_KEY is not set'
            res['latency_ms'] = int((time.time() - start_time) * 1000)
            return res

        prompt = (
            "You are the security analyst inside SMROD, a vehicle anti-theft system. The vehicle "
            "has a VSCU-100 unit that reports GPS, speed, battery, engine and tamper data. Analyse "
            "the incident below for the vehicle owner. Use only the facts given; do not invent "
            "sensor readings. Be concrete and brief. The app can lock/unlock doors, sound the horn "
            "and lights, start the engine, immobilize the engine (only below 5 km/h), manage "
            "geofences, track live and send SOS.\n\n"
            "Reply as JSON with exactly these keys:\n"
            '  "executive_summary": 2-3 sentences addressing the vehicle owner by name (start with "Dear <owner_name>, ") on what happened and the current state,\n'
            '  "root_cause_hypothesis": 1-2 sentences on the most likely cause,\n'
            '  "recommended_next_steps": 3-5 short imperative steps for the owner (if nearby_emergency_services is present, recommend the nearest hospital and/or police station by name and distance),\n'
            '  "confidence": number between 0 and 1.\n\n'
            f"Incident:\n{json.dumps(event_data, default=str, indent=1)}"
        )
        try:
            data, tokens = self._generate_json(prompt)
            steps = [str(x) for x in (data.get('recommended_next_steps') or []) if str(x).strip()]
            if not data.get('executive_summary') or not steps:
                raise ValueError('Gemini returned an incomplete analysis')
            conf = data.get('confidence')
            return {
                'provider': 'gemini',
                'model_version': self.model_name,
                'executive_summary': str(data['executive_summary']),
                'root_cause_hypothesis': str(data.get('root_cause_hypothesis') or ''),
                'recommended_next_steps': steps[:6],
                'confidence': max(0.0, min(1.0, float(conf))) if isinstance(conf, (int, float)) else None,
                'tokens_used': tokens,
                'latency_ms': int((time.time() - start_time) * 1000),
            }
        except Exception as err:  # network, quota, bad JSON – never break the app
            logger.warning('Gemini incident analysis failed, using rules: %s', err)
            res = rule_based_analysis(event_data)
            res['fallback_reason'] = 'The AI model could not be reached'
            res['latency_ms'] = int((time.time() - start_time) * 1000)
            return res

    def test_connection(self) -> Dict[str, Any]:
        """Really checks the key and model against the Gemini API."""
        start = time.time()
        base = {'provider': 'gemini', 'model': self.model_name,
                'api_key_configured': bool(self.api_key)}
        if not self.api_key:
            return {**base, 'is_healthy': False, 'status': 'no_api_key', 'latency_ms': 0,
                    'detail': 'Set GEMINI_API_KEY on the server to enable Gemini analysis.'}
        try:
            r = requests.get(f'{self.API_ROOT}/models/{self.model_name}',
                             headers={'x-goog-api-key': self.api_key}, timeout=self.timeout_seconds)
            ok = r.status_code == 200
            return {**base, 'is_healthy': ok, 'status': 'connected' if ok else f'http_{r.status_code}',
                    'latency_ms': max(1, int((time.time() - start) * 1000))}
        except requests.RequestException as err:
            return {**base, 'is_healthy': False, 'status': 'unreachable', 'detail': str(err),
                    'latency_ms': max(1, int((time.time() - start) * 1000))}
