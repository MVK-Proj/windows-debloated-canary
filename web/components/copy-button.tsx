"use client"

import { useState } from "react"
import { Copy, Check } from "lucide-react"
import { cn } from "@/lib/utils"

interface CopyButtonProps {
  text: string
  className?: string
  label?: string
  variant?: "ghost" | "outline"
}

export function CopyButton({ text, className, label, variant = "ghost" }: CopyButtonProps) {
  const [copied, setCopied] = useState(false)

  const handleCopy = async () => {
    try {
      await navigator.clipboard.writeText(text)
      setCopied(true)
      setTimeout(() => setCopied(false), 2000)
    } catch {
      // fallback for older browsers
      const el = document.createElement("textarea")
      el.value = text
      document.body.appendChild(el)
      el.select()
      document.execCommand("copy")
      document.body.removeChild(el)
      setCopied(true)
      setTimeout(() => setCopied(false), 2000)
    }
  }

  if (variant === "outline") {
    return (
      <button
        onClick={handleCopy}
        className={cn(
          "flex items-center gap-2 text-sm border rounded-lg px-4 py-2.5 transition-all duration-150",
          copied
            ? "border-green-500/40 text-green-400 bg-green-500/5"
            : "border-zinc-700 text-zinc-400 hover:border-zinc-500 hover:text-white",
          className
        )}
      >
        {copied ? (
          <Check className="w-3.5 h-3.5 shrink-0" />
        ) : (
          <Copy className="w-3.5 h-3.5 shrink-0" />
        )}
        {label ? (copied ? "Copied!" : label) : copied ? "Copied!" : "Copy"}
      </button>
    )
  }

  return (
    <button
      onClick={handleCopy}
      className={cn(
        "flex items-center gap-1.5 text-xs transition-all duration-150 shrink-0 px-2 py-1 rounded",
        copied
          ? "text-green-400"
          : "text-zinc-500 hover:text-zinc-300",
        className
      )}
      aria-label="Copy to clipboard"
    >
      {copied ? (
        <Check className="w-3.5 h-3.5" />
      ) : (
        <Copy className="w-3.5 h-3.5" />
      )}
      <span>{copied ? "Copied" : "Copy"}</span>
    </button>
  )
}
