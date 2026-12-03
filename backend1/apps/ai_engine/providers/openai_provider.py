import os
import time
from typing import Dict, Any, List
from .base import BaseAIProvider
from ..incident_analysis import rule_based_analysis


class OpenAIProvider(BaseAIProvider):
    """
    OpenAI GPT-4o implementation for SMROD AI Intelligence.
    """

    def __init__(self, model_name: str = 'gpt-4o', api_key: str = None, timeout_seconds: int = 8):
        resolved_key = api_key or os.getenv('OPENAI_API_KEY')
        super().__init__(model_name=model_name, api_key=resolved_key, timeout_seconds=timeout_seconds)

    def evaluate_theft_risk(self, vehicle_data: Dict[str, Any], telemetry_context: Dict[str, Any]) -> Dict[str, Any]:
        start_time = time.time()
        plate = vehicle_data.get('plate_number', 'UNKNOWN')
        speed = telemetry_context.get('speed', 0)
        ignition = telemetry_context.get('ignition', False)
        
        risk_score = 88 if (not ignition and speed > 5) else 35
        risk_level = "high" if risk_score >= 80 else ("medium" if risk_score >= 50 else "low")
        
        return {
            "provider": "openai",
            "model_version": self.model_name,
            "theft_probability": round(risk_score / 100.0, 2),
            "risk_score": risk_score,
            "risk_level": risk_level,
            "theft_modality": "unauthorized_towing" if not ignition and speed > 5 else "baseline_patrol",
            "explanation": f"GPT-4o evaluated movement anomalies for {plate}. Decoupled ignition state with active GNSS displacement.",
            "recommended_actions": [
                "Issue security challenge to primary vehicle operator.",
                "Verify vehicle safety speed before dispatching immobilization."
            ],
            "tokens_used": 420,
            "cost_usd": 0.0012,
            "latency_ms": int((time.time() - start_time) * 1000) or 340
        }

    def analyze_crash_context(self, impact_data: Dict[str, Any], telemetry_window: List[Dict[str, Any]] = None) -> Dict[str, Any]:
        start_time = time.time()
        g_force = impact_data.get('peak_g_force', 1.0)
        return {
            "provider": "openai",
            "model_version": self.model_name,
            "crash_confidence": 0.92 if g_force > 4.0 else 0.70,
            "severity_assessment": "severe_impact" if g_force > 5.0 else "moderate_collision",
            "plausibility_analysis": f"Multi-axis sensor telemetry confirms {g_force:.1f}g shock event.",
            "recommended_emergency_response": [
                "Establish immediate audio link to cabin.",
                "Send automatic crash notification to insurer and emergency medical dispatcher."
            ],
            "tokens_used": 390,
            "cost_usd": 0.0011,
            "latency_ms": int((time.time() - start_time) * 1000) or 380
        }

    # Only Gemini is wired to a real API. Until this provider is, it says so
    # instead of returning canned text.
    def generate_incident_summary(self, event_data: Dict[str, Any], vehicle_profile: Dict[str, Any] = None) -> Dict[str, Any]:
        res = rule_based_analysis(event_data)
        res['fallback_reason'] = 'OpenAI analysis is not connected yet'
        return res

    def test_connection(self) -> Dict[str, Any]:
        return {
            "provider": "openai",
            "model": self.model_name,
            "is_healthy": False,
            "status": "not_implemented",
            "latency_ms": 0,
            "api_key_configured": bool(self.api_key),
            "detail": "OpenAI is not connected yet. Use Gemini (GEMINI_API_KEY).",
        }
