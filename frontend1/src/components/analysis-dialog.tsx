import { useQuery } from '@tanstack/react-query'
import { BrainCircuit, Loader2 } from 'lucide-react'

import { Dialog, DialogContent, DialogDescription, DialogHeader, DialogTitle } from '@/components/ui/dialog'
import { api } from '@/lib/api'
import type { AiAnalysis, Incident } from '@/lib/types'
import { label } from '@/lib/utils'

export function AnalysisDialog({ incident, onClose }: { incident: Incident | null; onClose: () => void }) {
  const q = useQuery({
    queryKey: ['analyze', incident?.id],
    queryFn: () =>
      api<AiAnalysis>(`/ai/events/${incident!.id}/analyze/`, {
        body: {
          event_id: incident!.id,
          eventType: incident!.event_type,
          vehiclePlate: incident!.vehicle_plate,
          focus_area: 'full_synthesis',
        },
      }),
    enabled: !!incident,
    staleTime: Infinity,
  })
  return (
    <Dialog open={!!incident} onOpenChange={(o) => !o && onClose()}>
      <DialogContent className="sm:max-w-lg">
        <DialogHeader>
          <DialogTitle className="flex items-center gap-2"><BrainCircuit className="text-primary size-5" /> AI investigation</DialogTitle>
          <DialogDescription>{incident && `${label(incident.event_type)} · ${incident.vehicle_plate}`}</DialogDescription>
        </DialogHeader>
        {q.isLoading && <p className="text-muted-foreground flex items-center gap-2 text-sm"><Loader2 className="size-4 animate-spin" /> Analysing telemetry…</p>}
        {q.error && <p className="text-destructive text-sm">{(q.error as Error).message}</p>}
        {q.data && (
          <div className="space-y-4 text-sm">
            <section>
              <h4 className="mb-1 font-medium">Summary</h4>
              <p className="text-muted-foreground">{q.data.executive_summary}</p>
            </section>
            <section>
              <h4 className="mb-1 font-medium">Likely cause</h4>
              <p className="text-muted-foreground">{q.data.root_cause_hypothesis}</p>
            </section>
            <section>
              <h4 className="mb-1 font-medium">Recommended next steps</h4>
              <ol className="text-muted-foreground list-decimal space-y-1 pl-5">
                {q.data.recommended_next_steps.map((s) => <li key={s}>{s}</li>)}
              </ol>
            </section>
            <p className="text-muted-foreground text-xs">
              Model {q.data.model_version ?? 'unknown'}
              {q.data.confidence != null && ` · confidence ${Math.round(q.data.confidence * 100)}%`}
            </p>
          </div>
        )}
      </DialogContent>
    </Dialog>
  )
}
