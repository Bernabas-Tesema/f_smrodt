import { useState } from 'react'
import { Check, Copy } from 'lucide-react'

import { Button } from '@/components/ui/button'

export function CopyField({ value }: { value: string }) {
  const [done, setDone] = useState(false)
  return (
    <div className="bg-muted flex items-center gap-2 rounded-md p-2">
      <code className="flex-1 font-mono text-xs break-all">{value}</code>
      <Button
        size="icon"
        variant="ghost"
        aria-label="Copy"
        onClick={() => {
          navigator.clipboard?.writeText(value).then(() => {
            setDone(true)
            setTimeout(() => setDone(false), 1500)
          })
        }}
      >
        {done ? <Check /> : <Copy />}
      </Button>
    </div>
  )
}
