import Link from "next/link"
import { Github, Terminal, Download, ArrowLeft } from "lucide-react"
import { CommandBuilder } from "@/components/command-builder"

const GITHUB = "https://github.com/Mykola-08/windows-debloated-canary"

export const metadata = {
  title: "Command Builder — Windows Debloated Canary",
  description: "Configure your debloat preferences and generate a personalized PowerShell command.",
}

export default function SetupPage() {
  return (
    <div className="min-h-screen bg-black text-white">

      {/* NAV */}
      <header className="fixed top-0 inset-x-0 z-50 border-b border-zinc-900 bg-black/75 backdrop-blur-xl">
        <div className="max-w-6xl mx-auto px-6 h-14 flex items-center justify-between">

          <Link href="/" className="flex items-center gap-2.5 group">
            <span className="w-6 h-6 rounded-[5px] bg-[#0078D4] flex items-center justify-center text-[11px] font-black text-white leading-none select-none group-hover:bg-[#106EBE] transition-colors">
              W
            </span>
            <span className="text-sm font-semibold tracking-tight hidden sm:block">Windows Debloated Canary</span>
            <span className="text-sm font-semibold sm:hidden">WDC</span>
          </Link>

          <nav className="flex items-center gap-1">
            <Link
              href="/"
              className="flex items-center gap-1.5 text-sm text-zinc-400 hover:text-white transition-colors px-3 py-1.5 rounded-md hover:bg-white/5"
            >
              <ArrowLeft className="w-4 h-4" />
              <span className="hidden sm:inline">Back</span>
            </Link>
            <Link
              href={GITHUB}
              className="flex items-center gap-1.5 text-sm text-zinc-400 hover:text-white transition-colors px-3 py-1.5 rounded-md hover:bg-white/5"
            >
              <Github className="w-4 h-4" />
              <span className="hidden sm:inline">GitHub</span>
            </Link>
          </nav>
        </div>
      </header>

      {/* HERO */}
      <section className="pt-28 pb-12 px-6">
        <div className="max-w-6xl mx-auto">

          <div className="inline-flex items-center gap-2 mb-6 border border-zinc-800 bg-zinc-950 rounded-full pl-2.5 pr-4 py-1.5">
            <Terminal className="w-3.5 h-3.5 text-[#0078D4]" />
            <span className="text-xs font-mono text-zinc-500">Command Builder</span>
          </div>

          <h1 className="text-4xl sm:text-5xl font-bold tracking-tight leading-[1.06] mb-4">
            Build your command.
            <br />
            <span className="text-zinc-500">Your settings, your machine.</span>
          </h1>

          <p className="text-lg text-zinc-400 max-w-xl leading-relaxed mb-3">
            Pick a profile, toggle features on or off, add dev tools — and get
            a personalized{" "}
            <code className="text-zinc-200 bg-zinc-900 rounded px-1.5 py-0.5 text-sm">
              Invoke-WinDeepDebloat.ps1
            </code>{" "}
            command ready to copy and run.
          </p>

          <p className="text-sm text-zinc-600 mb-10">
            The command updates live as you configure.{" "}
            <Link
              href="/#install"
              className="text-zinc-500 hover:text-white underline underline-offset-2 transition-colors"
            >
              Need to install first? →
            </Link>
          </p>

          <div className="h-px bg-zinc-900 mb-10" />

          <CommandBuilder />
        </div>
      </section>

      {/* FOOTER */}
      <footer className="py-10 px-6 mt-12 border-t border-zinc-900">
        <div className="max-w-6xl mx-auto flex flex-col sm:flex-row items-start sm:items-center justify-between gap-4">
          <p className="text-xs text-zinc-700">
            MIT License · Windows 10 / 11 ·{" "}
            <a href={GITHUB} className="hover:text-zinc-400 transition-colors underline underline-offset-2">
              GitHub
            </a>
          </p>
          <Link
            href="/#install"
            className="flex items-center gap-1.5 text-xs text-zinc-600 hover:text-white transition-colors"
          >
            <Download className="w-3.5 h-3.5" />
            One-liner installer
          </Link>
        </div>
      </footer>

    </div>
  )
}
