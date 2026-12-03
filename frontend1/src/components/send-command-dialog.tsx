import { useEffect, useState } from 'react'
import { AlertTriangle } from 'lucide-react'

import { Field } from '@/components/page'
import { Button } from '@/components/ui/button'
import { Dialog, DialogContent, DialogDescription, DialogFooter, DialogHeader, DialogTitle } from '@/components/ui/dialog'
import { Select, SelectContent, SelectItem, SelectTrigger, SelectValue } from '@/components/ui/select'
import { api } from '@/lib/api'
import { useAction, useAll } from '@/lib/queries'
import { COMMAND_TYPES, type Command, type Vehicle } from '@/lib/types'

export function SendCommandDialog({ open, onOpenChange, vehicle }: {
  open: boolean
  onOpenChange: (o: boolean) => void
  vehicle?: Vehicle
}) {
  const vehicles = useAll<Vehicle>('/admin/vehicles/')
  const [vehicleId, setVehicleId] = useState(vehicle?.id ?? '')
  const [type, setType] = useState('lock_doors')
  useEffect(() => {
    if (open) setVehicleId(vehicle?.id ?? '')
  }, [open, vehicle])

  const selected = vehicle ?? vehicles.data?.find((v) => v.id === vehicleId)
  const send = useAction(
    () => api<Command>('/admin/commands/', { body: { vehicle: vehicleId, command_type: type } }),
    {
      success: 'Command queued — the device will pick it up on its next poll',
      invalidate: ['/admin/commands/', '/admin/vehicles/', '/admin/dashboard/'],
      onSuccess: () => onOpenChange(false),
    },
  )
  const gated = type === 'immobilize' && (selected?.current_speed ?? 0) > 5

  return (
    <Dialog open={open} onOpenChange={onOpenChange}>
      <DialogContent>
        <DialogHeader>
          <DialogTitle>Send remote command</DialogTitle>
          <DialogDescription>Queued for the vehicle's VSCU-100 and logged in the audit trail.</DialogDescription>
        </DialogHeader>
        {!vehicle && (
          <Field label="Vehicle">
            <Select value={vehicleId} onValueChange={setVehicleId}>
              <SelectTrigger className="w-full"><SelectValue placeholder="Choose a vehicle" /></SelectTrigger>
              <SelectContent>
                {vehicles.data?.filter((v) => v.device).map((v) => (
                  <SelectItem key={v.id} value={v.id}>{v.plate_number} · {v.make} {v.model}</SelectItem>
                ))}
              </SelectContent>
            </Select>
          </Field>
        )}
        <Field label="Command">
          <Select value={type} onValueChange={setType}>
            <SelectTrigger className="w-full"><SelectValue /></SelectTrigger>
            <SelectContent>
              {COMMAND_TYPES.map(([v, l]) => <SelectItem key={v} value={v}>{l}</SelectItem>)}
            </SelectContent>
          </Select>
        </Field>
        {gated && (
          <p className="text-destructive flex items-start gap-2 text-sm">
            <AlertTriangle className="mt-0.5 size-4 shrink-0" />
            Safety gate: {selected?.plate_number} is moving at {Math.round(selected?.current_speed ?? 0)} km/h.
            Immobilize is only allowed below 5 km/h.
          </p>
        )}
        {selected && !selected.device && (
          <p className="text-destructive text-sm">This vehicle has no VSCU-100 paired.</p>
        )}
        <DialogFooter>
          <Button variant="outline" onClick={() => onOpenChange(false)}>Cancel</Button>
          <Button
            variant={type === 'immobilize' ? 'destructive' : 'default'}
            disabled={!vehicleId || gated || send.isPending || (selected && !selected.device)}
            onClick={() => send.mutate(undefined)}
          >
            {send.isPending ? 'Sending…' : 'Send command'}
          </Button>
        </DialogFooter>
      </DialogContent>
    </Dialog>
  )
}
