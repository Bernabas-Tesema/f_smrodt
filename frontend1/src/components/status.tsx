import { Badge } from '@/components/ui/badge'
import { label } from '@/lib/utils'

type V = 'success' | 'warning' | 'danger' | 'muted' | 'outline' | 'secondary'

const SEVERITY: Record<string, V> = { critical: 'danger', high: 'danger', moderate: 'warning', low: 'muted' }
const INCIDENT: Record<string, V> = { new: 'danger', acknowledged: 'warning', investigating: 'warning', resolved: 'success' }
const COMMAND: Record<string, V> = {
  queued: 'muted', dispatched: 'warning', acknowledged: 'warning', executed: 'success', failed: 'danger',
}
const SECURITY: Record<string, V> = { normal: 'success', warning: 'warning', critical: 'danger' }
const RISK: Record<string, V> = { critical: 'danger', high: 'danger', medium: 'warning', low: 'success' }

function make(map: Record<string, V>) {
  return function StatusBadge({ value }: { value?: string | null }) {
    return <Badge variant={map[value ?? ''] ?? 'outline'}>{label(value)}</Badge>
  }
}

export const SeverityBadge = make(SEVERITY)
export const IncidentStatusBadge = make(INCIDENT)
export const CommandStatusBadge = make(COMMAND)
export const SecurityBadge = make(SECURITY)
export const RiskBadge = make(RISK)

export function OnlineBadge({ online }: { online: boolean }) {
  return (
    <Badge variant={online ? 'success' : 'muted'}>
      <span className={`size-1.5 rounded-full ${online ? 'bg-success' : 'bg-muted-foreground'}`} />
      {online ? 'Online' : 'Offline'}
    </Badge>
  )
}
