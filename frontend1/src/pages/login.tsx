import { useState } from 'react'
import { Loader2, ShieldCheck } from 'lucide-react'
import { toast } from 'sonner'

import { Button } from '@/components/ui/button'
import { Card, CardContent, CardDescription, CardHeader, CardTitle } from '@/components/ui/card'
import { Dialog, DialogContent, DialogDescription, DialogFooter, DialogHeader, DialogTitle } from '@/components/ui/dialog'
import { Input } from '@/components/ui/input'
import { Label } from '@/components/ui/label'
import { api } from '@/lib/api'
import { useAuth } from '@/lib/auth'

export function LoginPage() {
  const { login } = useAuth()
  const [email, setEmail] = useState('')
  const [password, setPassword] = useState('')
  const [busy, setBusy] = useState(false)
  const [error, setError] = useState<string | null>(null)
  const [resetOpen, setResetOpen] = useState(false)
  const [resetEmail, setResetEmail] = useState('')

  async function submit(e: React.FormEvent) {
    e.preventDefault()
    setBusy(true)
    setError(null)
    try {
      await login(email.trim(), password)
    } catch (err) {
      setError((err as Error).message)
    } finally {
      setBusy(false)
    }
  }

  async function sendReset(e: React.FormEvent) {
    e.preventDefault()
    try {
      const r = await api<{ detail: string }>('/auth/password-reset/', { body: { email: resetEmail }, auth: false })
      toast.success(r.detail)
      setResetOpen(false)
    } catch (err) {
      toast.error((err as Error).message)
    }
  }

  return (
    <div className="grid min-h-svh lg:grid-cols-2">
      <div className="bg-sidebar text-sidebar-foreground relative hidden flex-col justify-between overflow-hidden p-10 lg:flex">
        <div className="absolute -top-32 -right-32 size-[28rem] rounded-full bg-[radial-gradient(circle,oklch(0.6_0.15_150/0.35),transparent_65%)]" />
        <div className="relative flex items-center gap-3">
          <img src="/logo.png" alt="" className="size-11 rounded-full bg-white p-0.5" />
          <div>
            <div className="text-lg font-bold italic">SMROD AIOT TECH</div>
            <div className="text-sidebar-muted text-sm">VSCU-100 Operations Console</div>
          </div>
        </div>
        <div className="relative max-w-md space-y-4">
          <h2 className="text-3xl leading-tight font-semibold text-white">
            Every vehicle, device and incident in one place.
          </h2>
          <ul className="text-sidebar-foreground/80 space-y-2 text-sm">
            {[
              'Live fleet positions and device health',
              'Incidents with AI investigation and risk scoring',
              'Remote commands with a 5 km/h immobilizer safety gate',
              'Role-based access and a full audit trail',
            ].map((t) => (
              <li key={t} className="flex items-center gap-2">
                <ShieldCheck className="text-primary size-4" /> {t}
              </li>
            ))}
          </ul>
        </div>
        <div className="text-sidebar-muted relative text-xs">Innovating for a Safer Tomorrow</div>
      </div>

      <div className="flex items-center justify-center p-6">
        <Card className="w-full max-w-sm">
          <CardHeader>
            <img src="/logo.png" alt="" className="mb-2 size-12 rounded-full bg-white p-0.5 shadow lg:hidden" />
            <CardTitle className="text-xl">Sign in</CardTitle>
            <CardDescription>Staff accounts only. Vehicle owners use the SMROD mobile app.</CardDescription>
          </CardHeader>
          <CardContent>
            <form onSubmit={submit} className="grid gap-4">
              <div className="grid gap-1.5">
                <Label htmlFor="email">Email</Label>
                <Input id="email" type="email" autoComplete="username" value={email} onChange={(e) => setEmail(e.target.value)} required />
              </div>
              <div className="grid gap-1.5">
                <div className="flex items-center justify-between">
                  <Label htmlFor="password">Password</Label>
                  <button
                    type="button"
                    className="text-primary text-xs hover:underline"
                    onClick={() => {
                      setResetEmail(email)
                      setResetOpen(true)
                    }}
                  >
                    Forgot password?
                  </button>
                </div>
                <Input id="password" type="password" autoComplete="current-password" value={password} onChange={(e) => setPassword(e.target.value)} required />
              </div>
              {error && <p className="text-destructive text-sm">{error}</p>}
              <Button type="submit" disabled={busy}>
                {busy && <Loader2 className="animate-spin" />} Sign in
              </Button>
            </form>
          </CardContent>
        </Card>
      </div>

      <Dialog open={resetOpen} onOpenChange={setResetOpen}>
        <DialogContent>
          <form onSubmit={sendReset} className="grid gap-4">
            <DialogHeader>
              <DialogTitle>Reset password</DialogTitle>
              <DialogDescription>We'll email you a link to choose a new password.</DialogDescription>
            </DialogHeader>
            <Input type="email" value={resetEmail} onChange={(e) => setResetEmail(e.target.value)} required />
            <DialogFooter>
              <Button type="submit">Send link</Button>
            </DialogFooter>
          </form>
        </DialogContent>
      </Dialog>
    </div>
  )
}
