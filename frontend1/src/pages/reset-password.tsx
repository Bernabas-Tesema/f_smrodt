import { useState } from 'react'
import { Link, useSearchParams } from 'react-router-dom'
import { toast } from 'sonner'

import { Button } from '@/components/ui/button'
import { Card, CardContent, CardDescription, CardHeader, CardTitle } from '@/components/ui/card'
import { Input } from '@/components/ui/input'
import { api } from '@/lib/api'

/** Target of the emailed link: /reset-password?uid=…&token=… */
export function ResetPasswordPage() {
  const [params] = useSearchParams()
  const [pw, setPw] = useState('')
  const [done, setDone] = useState(false)
  const [busy, setBusy] = useState(false)

  async function submit(e: React.FormEvent) {
    e.preventDefault()
    setBusy(true)
    try {
      await api('/auth/password-reset/confirm/', {
        auth: false,
        body: { uid: params.get('uid'), token: params.get('token'), new_password: pw },
      })
      setDone(true)
    } catch (err) {
      toast.error((err as Error).message)
    } finally {
      setBusy(false)
    }
  }

  return (
    <div className="flex min-h-svh items-center justify-center p-6">
      <Card className="w-full max-w-sm">
        <CardHeader>
          <CardTitle>Choose a new password</CardTitle>
          <CardDescription>{done ? 'Your password was updated.' : 'Use at least 8 characters.'}</CardDescription>
        </CardHeader>
        <CardContent>
          {done ? (
            <p className="text-sm">
              Sign in to the SMROD app or <Link className="text-primary underline" to="/">the console</Link>.
            </p>
          ) : (
            <form onSubmit={submit} className="grid gap-4">
              <Input type="password" value={pw} onChange={(e) => setPw(e.target.value)} minLength={8} required autoComplete="new-password" />
              <Button disabled={busy}>Update password</Button>
            </form>
          )}
        </CardContent>
      </Card>
    </div>
  )
}
