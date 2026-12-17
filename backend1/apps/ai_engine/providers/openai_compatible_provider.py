import json
import logging
import os
import time
from typing import Any, Dict, List

import requests

from .base import BaseAIProvider
from ..incident_analysis import RULES_MODEL, RULES_PROVIDER, rule_based_analysis

logger = logging.getLogger('smrod.ai.openai_compat')


class OpenAICompatibleProvider(BaseAIProvider):
    """Shared implementation for OpenAI-compatible Chat Completions APIs (OpenRouter, Groq)."""

    provider_id: str = 'openrouter'
    api_base: str = 'https://openrouter.ai/api/v1'

    def __init__(
        self,
        model_name: str,
        api_key: str | None,
        provider_id: str,
        api_base: str,
        timeout_seconds: int = 20,
    ):
        self.provider_id = provider_id
        self.api_base = api_base.rstrip('/')
        super().__init__(model_name=model_name, api_key=api_key, timeout_seconds=timeout_seconds)

    def _headers(self) -> Dict[str, str]:
        return {
            'Authorization': f'Bearer {self.api_key}',
            'Content-Type': 'application/json',
        }

    def _chat_json(self, prompt: str) -> tuple[Dict[str, Any], int]:
        r = requests.post(
            f'{self.api_base}/chat/completions',
            headers=self._headers(),
            json={
                'model': self.model_name,
                'messages': [
                    {'role': 'system', 'content': 'Reply with valid JSON only.'},
                    {'role': 'user', 'content': prompt},
                ],
                'temperature': 0.3,
                'response_format': {'type': 'json_object'},
            },
            timeout=self.timeout_seconds,
        )
        r.raise_for_status()
        body = r.json()
        text = body['choices'][0]['message']['content']
        tokens = int((body.get('usage') or {}).get('total_tokens') or 0)
        return json.loads(text), tokens

    def evaluate_theft_risk(
        self,
        vehicle_data: Dict[str, Any],
        telemetry_context: Dict[str, Any],
    ) -> Dict[str, Any]:
        start_time = time.time()
        plate = vehicle_data.get('plate_number', 'UNKNOWN')
        speed = telemetry_context.get('speed', 0)
        ignition = telemetry_context.get('ignition', False)
        risk_score = 90 if (not ignition and speed > 10) else 28
        return {
            'provider': RULES_PROVIDER,
            'model_version': RULES_MODEL,
            'theft_probability': round(risk_score / 100.0, 2),
            'risk_score': risk_score,
            'risk_level': 'critical' if risk_score >= 80 else 'low',
            'theft_modality': 'towing' if (not ignition and speed > 10) else 'low_anomaly',
            'explanation': f'Telemetry evaluated for {plate} (speed {speed} km/h, ignition {ignition}).',
            'recommended_actions': ['Verify vehicle status in the SMROD console.'],
            'tokens_used': 0,
            'cost_usd': 0.0,
            'latency_ms': int((time.time() - start_time) * 1000) or 50,
        }

    def analyze_crash_context(
        self,
        impact_data: Dict[str, Any],
        telemetry_window: List[Dict[str, Any]] = None,
    ) -> Dict[str, Any]:
        start_time = time.time()
        g_force = impact_data.get('peak_g_force', 1.0)
        return {
            'provider': RULES_PROVIDER,
            'model_version': RULES_MODEL,
            'crash_confidence': 0.95 if g_force >= 6.0 else 0.80,
            'severity_assessment': 'severe_impact' if g_force >= 6.0 else 'moderate_collision',
            'plausibility_analysis': f'Impact telemetry recorded {g_force:.1f}g peak acceleration.',
            'recommended_emergency_response': [
                'Announce to nearest hospital and police station.',
                'Trigger dashboard voice alarm and contact vehicle owner.',
            ],
            'tokens_used': 0,
            'cost_usd': 0.0,
            'latency_ms': int((time.time() - start_time) * 1000) or 50,
        }

    def generate_incident_summary(
        self,
        event_data: Dict[str, Any],
        vehicle_profile: Dict[str, Any] = None,
    ) -> Dict[str, Any]:
        start_time = time.time()
        if not self.api_key:
            res = rule_based_analysis(event_data)
            res['fallback_reason'] = f'{self.provider_id} API key is not set'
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
            data, tokens = self._chat_json(prompt)
            steps = [str(x) for x in (data.get('recommended_next_steps') or []) if str(x).strip()]
            if not data.get('executive_summary') or not steps:
                raise ValueError(f'{self.provider_id} returned an incomplete analysis')
            conf = data.get('confidence')
            return {
                'provider': self.provider_id,
                'model_version': self.model_name,
                'executive_summary': str(data['executive_summary']),
                'root_cause_hypothesis': str(data.get('root_cause_hypothesis') or ''),
                'recommended_next_steps': steps[:6],
                'confidence': max(0.0, min(1.0, float(conf))) if isinstance(conf, (int, float)) else None,
                'tokens_used': tokens,
                'latency_ms': int((time.time() - start_time) * 1000),
            }
        except Exception as err:
            logger.warning('%s incident analysis failed: %s', self.provider_id, err)
            raise

    def test_connection(self) -> Dict[str, Any]:
        start = time.time()
        base = {
            'provider': self.provider_id,
            'model': self.model_name,
            'api_key_configured': bool(self.api_key),
        }
        if not self.api_key:
            return {**base, 'is_healthy': False, 'status': 'no_api_key', 'latency_ms': 0}
        try:
            r = requests.get(
                f'{self.api_base}/models',
                headers=self._headers(),
                timeout=self.timeout_seconds,
            )
            ok = r.status_code == 200
            return {
                **base,
                'is_healthy': ok,
                'status': 'connected' if ok else f'http_{r.status_code}',
                'latency_ms': max(1, int((time.time() - start) * 1000)),
            }
        except requests.RequestException as err:
            return {
                **base,
                'is_healthy': False,
                'status': 'unreachable',
                'detail': str(err),
                'latency_ms': max(1, int((time.time() - start) * 1000)),
            }


class OpenRouterProvider(OpenAICompatibleProvider):
    def __init__(self, model_name: str | None = None, api_key: str | None = None, timeout_seconds: int = 20):
        super().__init__(
            model_name=model_name or os.getenv('OPENROUTER_MODEL', 'openai/gpt-4o-mini'),
            api_key=api_key or os.getenv('OPENROUTER_API_KEY'),
            provider_id='openrouter',
            api_base='https://openrouter.ai/api/v1',
            timeout_seconds=timeout_seconds,
        )


class GroqProvider(OpenAICompatibleProvider):
    def __init__(self, model_name: str | None = None, api_key: str | None = None, timeout_seconds: int = 20):
        super().__init__(
            model_name=model_name or os.getenv('GROQ_MODEL', 'llama-3.3-70b-versatile'),
            api_key=api_key or os.getenv('GROQ_API_KEY'),
            provider_id='groq',
            api_base='https://api.groq.com/openai/v1',
            timeout_seconds=timeout_seconds,
        )
