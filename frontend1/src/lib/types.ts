export type Role = 'super_admin' | 'admin' | 'operations' | 'support' | 'viewer' | 'owner'

export interface Me {
  id: number
  email: string
  full_name: string
  phone: string
  role: Role
  is_staff_role: boolean
}

export interface Paginated<T> {
  count: number
  next: string | null
  previous: string | null
  results: T[]
}

export interface DeviceSummary {
  id: string
  serial_number: string
  firmware_version: string
  battery_level: number
  lte_signal_rssi: number
  gnss_satellites: number
  last_ping_at: string | null
  online: boolean
}

export interface Vehicle {
  id: string
  plate_number: string
  vin: string | null
  make: string
  model: string
  year: number | null
  color: string
  owner_id: number | null
  owner_name: string
  owner_email: string
  owner_phone: string
  status: 'active' | 'inactive' | 'maintenance'
  security_status: 'normal' | 'warning' | 'critical'
  is_immobilized: boolean
  current_speed: number
  is_moving: boolean
  heading: number
  latitude: number | null
  longitude: number | null
  last_telemetry_at: string | null
  battery_voltage: number | null
  fuel_level: number | null
  odometer_km: number | null
  device: DeviceSummary | null
  created_at: string
  updated_at: string
}

export interface Device {
  id: string
  serial_number: string
  imei: string
  hardware_uid: string
  mac_address: string
  vehicle: string | null
  vehicle_plate: string | null
  connection_status: string
  online: boolean
  firmware_version: string
  battery_level: number
  battery_voltage: number
  lte_signal_rssi: number
  lte_operator: string
  gnss_satellites: number
  gnss_fix: string
  imu_status: string
  last_ping_at: string | null
  mcu_temperature: number
  uptime_seconds: number
  created_at: string
  api_key?: string
}

export type Severity = 'critical' | 'high' | 'moderate' | 'low'
export type IncidentStatus = 'new' | 'acknowledged' | 'investigating' | 'resolved'

export interface Incident {
  id: string
  vehicle: string
  vehicle_plate: string
  device: string | null
  device_serial: string | null
  event_type: string
  severity: Severity
  status: IncidentStatus
  risk_score: number
  latitude: number | null
  longitude: number | null
  location_name: string
  description: string
  assigned_operator: string
  resolution_notes: string
  telemetry_snapshot: Record<string, unknown>
  occurred_at: string
}

export interface Command {
  id: string
  vehicle: string
  vehicle_plate: string
  command_type: string
  status: 'queued' | 'dispatched' | 'acknowledged' | 'executed' | 'failed'
  issued_by: string
  operator_role: string
  safety_check_passed: boolean
  delivery_latency_ms: number | null
  execution_result: string
  created_at: string
}

export interface Geofence {
  id: string
  name: string
  fence_type: 'circle' | 'polygon'
  status: 'active' | 'inactive'
  center_lat: number
  center_lng: number
  radius_meters: number | null
  speed_limit_kmh: number | null
  breach_count_24h: number
  vehicles: string[]
  created_at: string
}

export interface AdminUser {
  id: number
  email: string
  full_name: string
  phone: string
  role: Role
  department: string
  is_active: boolean
  last_login: string | null
  date_joined: string
  vehicle_count: number
}

export interface AuditRecord {
  id: string
  timestamp: string
  actor_email: string
  actor_role: string
  action: string
  target_resource: string
  ip_address: string | null
  status: string
  details: string
}

export interface Dashboard {
  vehicles: { total: number; moving: number; immobilized: number; critical: number }
  devices: { total: number; online: number; unpaired: number }
  incidents: { open: number; critical_open: number; last_24h: number }
  commands_24h: number
  owners: number
  trend: { date: string; incidents: number }[]
  by_type: { event_type: string; count: number }[]
  recent_incidents: Incident[]
  fleet: {
    id: string
    plate_number: string
    name: string
    latitude: number
    longitude: number
    security_status: string
    is_moving: boolean
    speed: number
  }[]
}

export interface RiskFactor {
  raw_score: number
  weight: number
  weighted_contribution: number
}

export interface RiskRecord {
  id: string
  vehicle: string
  vehicle_plate: string
  vehicle_make: string
  vehicle_model: string
  current_score: number
  category: 'critical' | 'high' | 'medium' | 'low'
  factor_breakdown: Record<string, RiskFactor>
  primary_risk_factor: string
  last_calculated_at: string
}

export interface AiOverview {
  active_provider: string
  active_model: string
  metrics: {
    total_predictions_24h: number
    active_theft_incidents: number
    active_crash_alerts: number
    critical_risk_vehicles: number
    avg_inference_latency_ms: number
    cost_today_usd: number
    ai_uptime_pct: number
  }
  risk_distribution: Record<string, number>
  top_risk_vehicles: RiskRecord[]
}

export interface Prediction {
  id: string
  vehicle_plate: string
  prediction_type: 'theft' | 'crash'
  title: string
  risk_score: number
  risk_level: string
  confidence_score: number
  ai_explanation: string
  recommended_actions: string[]
  status: string
  created_at: string
}

export interface AiAnalysis {
  executive_summary: string
  root_cause_hypothesis: string
  recommended_next_steps: string[]
  model_version?: string
  confidence?: number
}

export interface AiFleetReport {
  title: string
  generated_at: string
  provider: string
  model_version: string
  executive_summary: string
  key_findings: string[]
  recommendations: string[]
  metrics_snapshot: {
    vehicles_total: number
    vehicles_moving: number
    vehicles_immobilized: number
    devices_total: number
    devices_online: number
    open_incidents: number
    sos_open: number
    critical_open: number
    commands_24h: number
  }
}

export const COMMAND_TYPES = [
  ['lock_doors', 'Lock doors'],
  ['unlock_doors', 'Unlock doors'],
  ['start_engine', 'Start engine'],
  ['trigger_alarm', 'Horn & lights'],
  ['immobilize', 'Immobilize engine'],
  ['mobilize', 'Release immobilizer'],
  ['diagnostics_ping', 'Diagnostics ping'],
  ['reboot_device', 'Reboot device'],
] as const

export const ROLES: [Role, string][] = [
  ['super_admin', 'Super admin'],
  ['admin', 'Admin'],
  ['operations', 'Operations'],
  ['support', 'Support'],
  ['viewer', 'Viewer'],
  ['owner', 'Vehicle owner'],
]

export const commandLabel = (t: string) =>
  COMMAND_TYPES.find(([v]) => v === t)?.[1] ?? t.replace(/_/g, ' ')

export interface EmergencyHospital {
  id: string
  name: string
  facility_type: 'hospital' | 'clinic' | 'police'
  phone: string
  latitude: number
  longitude: number
  address: string
  is_active: boolean
  created_at: string
  updated_at: string
}

export interface PostCrashLog {
  id: string
  incident: string | null
  vehicle: string | null
  vehicle_plate: string
  device_serial: string
  owner_name: string
  owner_phone: string
  event_type: string
  severity: string
  latitude: number | null
  longitude: number | null
  location_name: string
  nearest_hospital_name: string
  nearest_hospital_phone: string
  hospital_distance_km: number | null
  call_status: string
  sms_status: string
  sms_message: string
  telemetry_snapshot: Record<string, unknown>
  notes: string
  occurred_at: string
  created_at: string
}
