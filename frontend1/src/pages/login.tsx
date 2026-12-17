import { useState } from 'react'
import {
  ArrowRight,
  BrainCircuit,
  Eye,
  EyeOff,
  Loader2,
  Lock,
  LockKeyhole,
  Mail,
  Radar,
  ShieldAlert,
  ShieldCheck,
} from 'lucide-react'
import { toast } from 'sonner'

import { Button } from '@/components/ui/button'
import { Dialog, DialogContent, DialogDescription, DialogFooter, DialogHeader, DialogTitle } from '@/components/ui/dialog'
import { Input } from '@/components/ui/input'
import { Label } from '@/components/ui/label'
import { api } from '@/lib/api'
import { useAuth } from '@/lib/auth'

const CAPABILITIES = [
  {
    icon: Radar,
    title: 'Live Fleet Telemetry',
    desc: 'Real-time GPS tracking, speed & device health across every unit.',
  },
  {
    icon: BrainCircuit,
    title: 'AI Threat & Crash Analysis',
    desc: 'Automated risk scoring, crash alerts & emergency dispatch.',
  },
  {
    icon: LockKeyhole,
    title: '5 km/h Safety Gate',
    desc: 'Remote engine immobilization with built-in motion protection.',
  },
  {
    icon: ShieldCheck,
    title: 'Zero-Trust Audit Trail',
    desc: 'Role-based staff access with full command & action logging.',
  },
]

export function LoginPage() {
  const { login } = useAuth()
  const [email, setEmail] = useState('')
  const [password, setPassword] = useState('')
  const [showPassword, setShowPassword] = useState(false)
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
    <div className="relative grid min-h-svh overflow-hidden bg-[#060b10] text-slate-100 lg:grid-cols-12">
      {/* Ambient cyber-security background glows & subtle grid */}
      <div className="pointer-events-none fixed inset-0">
        <div className="absolute -top-40 -left-40 size-[34rem] rounded-full bg-emerald-500/15 blur-[130px]" />
        <div className="absolute right-[-10%] bottom-[-15%] size-[32rem] rounded-full bg-cyan-500/12 blur-[130px]" />
        <div
          className="absolute inset-0 opacity-[0.06]"
          style={{
            backgroundImage:
              'linear-gradient(to right, #34d399 1px, transparent 1px), linear-gradient(to bottom, #34d399 1px, transparent 1px)',
            backgroundSize: '48px 48px',
          }}
        />
      </div>

      {/* Left Showcase Panel */}
      <div className="relative hidden flex-col justify-between border-r border-white/10 p-10 xl:p-14 lg:col-span-7 lg:flex">
        <div className="flex items-center justify-between">
          <div className="flex items-center gap-3.5">
            <div className="relative">
              <div className="absolute -inset-1 rounded-full bg-emerald-500/35 blur-md" />
              <img src="/logo.png" alt="VSCU100" className="relative size-12 rounded-full border border-emerald-400/40 object-cover" />
            </div>
            <div>
              <div className="text-xl font-extrabold tracking-wide italic text-white">VSCU100</div>
              <div className="text-xs font-medium tracking-wider text-emerald-400/90 uppercase">
                Operations Command Console
              </div>
            </div>
          </div>

          <div className="inline-flex items-center gap-2 rounded-full border border-emerald-500/30 bg-emerald-500/10 px-3 py-1 text-xs font-medium text-emerald-300">
            <span className="size-2 animate-pulse rounded-full bg-emerald-400" />
            System Online
          </div>
        </div>

        <div className="my-auto max-w-xl space-y-8 py-8">
          <div className="space-y-4">
            <div className="inline-flex items-center gap-2 rounded-full border border-white/10 bg-white/5 px-3 py-1 text-xs text-slate-300">
              AI-Powered Vehicle Security Platform
            </div>
            <h1 className="text-4xl leading-[1.12] font-bold tracking-tight text-white xl:text-5xl">
              Command your fleet with{' '}
              <span className="bg-gradient-to-r from-emerald-400 via-teal-300 to-cyan-400 bg-clip-text text-transparent">
                real-time intelligence.
              </span>
            </h1>
            <p className="max-w-lg text-sm leading-relaxed text-slate-400">
              Monitor live vehicle telemetry, investigate AI-scored security incidents, and execute protected remote commands from one unified console.
            </p>
          </div>

          <div className="grid gap-3.5 sm:grid-cols-2">
            {CAPABILITIES.map(({ icon: Icon, title, desc }) => (
              <div
                key={title}
                className="group rounded-2xl border border-white/10 bg-white/[0.03] p-4 backdrop-blur-md transition duration-200 hover:border-emerald-400/35 hover:bg-white/[0.06]"
              >
                <div className="mb-2.5 inline-flex size-9 items-center justify-center rounded-xl bg-emerald-500/15 text-emerald-400 ring-1 ring-emerald-400/25">
                  <Icon className="size-4.5" />
                </div>
                <div className="text-sm font-semibold text-white">{title}</div>
                <div className="mt-1 text-xs leading-relaxed text-slate-400">{desc}</div>
              </div>
            ))}
          </div>
        </div>

        <div className="flex items-center justify-between border-t border-white/10 pt-5 text-xs text-slate-400">
          <span>Innovating for a Safer Tomorrow</span>
          <span className="font-mono text-slate-500">JWT · TLS 1.3 · OpenStreetMap</span>
        </div>
      </div>

      {/* Right Sign-In Panel */}
      <div className="relative flex items-center justify-center p-6 sm:p-10 lg:col-span-5">
        <div className="w-full max-w-md">
          <div className="relative overflow-hidden rounded-3xl border border-white/15 bg-slate-950/75 p-7 shadow-[0_24px_80px_-15px_rgba(16,185,129,0.22)] backdrop-blur-xl sm:p-9">
            <div className="absolute inset-x-0 top-0 h-1 bg-gradient-to-r from-emerald-400 via-teal-400 to-cyan-400" />

            <div className="mb-7 flex flex-col items-center text-center lg:items-start lg:text-left">
              <div className="relative mb-4 lg:hidden">
                <div className="absolute -inset-1 rounded-full bg-emerald-500/35 blur-md" />
                <img src="/logo.png" alt="VSCU100" className="relative size-14 rounded-full border border-emerald-400/40 object-cover" />
              </div>
              <span className="mb-1.5 text-xs font-semibold tracking-widest text-emerald-400 uppercase">
                Staff Access Portal
              </span>
              <h2 className="text-2xl font-bold tracking-tight text-white">Welcome back</h2>
              <p className="mt-1 text-sm text-slate-400">
                Sign in with your administrator credentials. Vehicle owners use the VSCU100 mobile app.
              </p>
            </div>

            <form onSubmit={submit} className="grid gap-5">
              <div className="grid gap-2">
                <Label htmlFor="email" className="text-xs font-medium text-slate-300">
                  Email address
                </Label>
                <div className="relative">
                  <Mail className="pointer-events-none absolute top-1/2 left-3.5 size-4 -translate-y-1/2 text-slate-400" />
                  <Input
                    id="email"
                    type="email"
                    placeholder="admin@example.com"
                    autoComplete="username"
                    value={email}
                    onChange={(e) => setEmail(e.target.value)}
                    className="h-11 rounded-xl border-white/15 bg-white/[0.04] pl-10 text-white placeholder:text-slate-500 focus-visible:border-emerald-400 focus-visible:ring-emerald-400/30"
                    required
                  />
                </div>
              </div>

              <div className="grid gap-2">
                <div className="flex items-center justify-between">
                  <Label htmlFor="password" className="text-xs font-medium text-slate-300">
                    Password
                  </Label>
                  <button
                    type="button"
                    className="text-xs font-medium text-emerald-400 transition hover:text-emerald-300 hover:underline"
                    onClick={() => {
                      setResetEmail(email)
                      setResetOpen(true)
                    }}
                  >
                    Forgot password?
                  </button>
                </div>
                <div className="relative">
                  <Lock className="pointer-events-none absolute top-1/2 left-3.5 size-4 -translate-y-1/2 text-slate-400" />
                  <Input
                    id="password"
                    type={showPassword ? 'text' : 'password'}
                    placeholder="••••••••"
                    autoComplete="current-password"
                    value={password}
                    onChange={(e) => setPassword(e.target.value)}
                    className="h-11 rounded-xl border-white/15 bg-white/[0.04] pr-10 pl-10 text-white placeholder:text-slate-500 focus-visible:border-emerald-400 focus-visible:ring-emerald-400/30"
                    required
                  />
                  <button
                    type="button"
                    aria-label={showPassword ? 'Hide password' : 'Show password'}
                    onClick={() => setShowPassword((v) => !v)}
                    className="absolute top-1/2 right-3 -translate-y-1/2 text-slate-400 transition hover:text-white"
                  >
                    {showPassword ? <EyeOff className="size-4" /> : <Eye className="size-4" />}
                  </button>
                </div>
              </div>

              {error && (
                <div className="flex items-start gap-2.5 rounded-xl border border-red-500/40 bg-red-500/10 px-3.5 py-2.5 text-xs text-red-200">
                  <ShieldAlert className="mt-0.5 size-4 shrink-0 text-red-400" />
                  <span>{error}</span>
                </div>
              )}

              <Button
                type="submit"
                disabled={busy}
                className="h-11 w-full rounded-xl bg-gradient-to-r from-emerald-500 to-teal-500 font-semibold text-slate-950 shadow-lg shadow-emerald-500/25 transition hover:from-emerald-400 hover:to-teal-400"
              >
                {busy ? (
                  <>
                    <Loader2 className="mr-2 size-4 animate-spin" />
                    Signing in...
                  </>
                ) : (
                  <>
                    Sign in to Console
                    <ArrowRight className="ml-2 size-4" />
                  </>
                )}
              </Button>
            </form>
          </div>
        </div>
      </div>

      <Dialog open={resetOpen} onOpenChange={setResetOpen}>
        <DialogContent>
          <form onSubmit={sendReset} className="grid gap-4">
            <DialogHeader>
              <DialogTitle>Reset password</DialogTitle>
              <DialogDescription>We&apos;ll email you a link to choose a new password.</DialogDescription>
            </DialogHeader>
            <Input
              type="email"
              placeholder="admin@example.com"
              value={resetEmail}
              onChange={(e) => setResetEmail(e.target.value)}
              required
            />
            <DialogFooter>
              <Button type="submit">Send link</Button>
            </DialogFooter>
          </form>
        </DialogContent>
      </Dialog>
    </div>
  )
}
