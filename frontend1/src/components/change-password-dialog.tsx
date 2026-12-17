import { useState } from 'react'
import { toast } from 'sonner'

import { Field } from '@/components/page'
import { Button } from '@/components/ui/button'
import { Dialog, DialogContent, DialogDescription, DialogFooter, DialogHeader, DialogTitle } from '@/components/ui/dialog'
import { Input } from '@/components/ui/input'
import { api, tokens } from '@/lib/api'

export function ChangePasswordDialog({ open, onOpenChange }: { open: boolean; onOpenChange: (o: boolean) => void }) {
  const [oldPw, setOld] = useState('')
  const [newPw, setNew] = useState('')
  const [busy, setBusy] = useState(false)

  async function submit(e: React.FormEvent) {
    e.preventDefault()
    setBusy(true)
    try {
      const data = await api<{ access: string; refresh: string }>('/auth/change-password/', {
        body: { old_password: oldPw, new_password: newPw },
      })
      tokens.set(data.access, data.refresh)
      toast.success('Password updated')
      setOld('')
      setNew('')
      onOpenChange(false)
    } catch (err) {
      toast.error((err as Error).message)
    } finally {
      setBusy(false)
    }
  }

  return (
    <Dialog open={open} onOpenChange={onOpenChange}>
      <DialogContent>
        <form onSubmit={submit} className="grid gap-4">
          <DialogHeader>
            <DialogTitle>Change password</DialogTitle>
            <DialogDescription>Use at least 8 characters.</DialogDescription>
          </DialogHeader>
          <Field label="Current password">
            <Input type="password" value={oldPw} onChange={(e) => setOld(e.target.value)} required autoComplete="current-password" />
          </Field>
          <Field label="New password">
            <Input type="password" value={newPw} onChange={(e) => setNew(e.target.value)} required minLength={8} autoComplete="new-password" />
          </Field>
          <DialogFooter>
            <Button type="submit" disabled={busy}>{busy ? 'Saving…' : 'Update password'}</Button>
          </DialogFooter>
        </form>
      </DialogContent>
    </Dialog>
  )
}
