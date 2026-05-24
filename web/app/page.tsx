import Link from "next/link"
import {
  Eye,
  FileJson,
  RotateCcw,
  Shield,
  Download,
  Github,
  Terminal,
  Settings,
  Lock,
  Paintbrush,
  Search,
  Globe,
  Trash2,
  Code2,
  Sparkles,
  CheckSquare,
  Zap,
  Wifi,
  Package,
  AlertTriangle,
  ShieldCheck,
  Cpu,
} from "lucide-react"
import { CopyButton } from "@/components/copy-button"

const GITHUB        = "https://github.com/Mykola-08/windows-debloated-canary"
const RAW_INSTALL   = "https://raw.githubusercontent.com/Mykola-08/windows-debloated-canary/main/Install.ps1"
const ZIP_URL       = "https://github.com/Mykola-08/windows-debloated-canary/archive/refs/heads/main.zip"
const CLONE_CMD     = "git clone https://github.com/Mykola-08/windows-debloated-canary.git"
const INSTALL_CMD   = "irm https://raw.githubusercontent.com/Mykola-08/windows-debloated-canary/main/Install.ps1 | iex"
const INSTALL_PERSISTENT = "& ([scriptblock]::Create((irm https://raw.githubusercontent.com/Mykola-08/windows-debloated-canary/main/Install.ps1))) -Persistent -LaunchGui"
const INSTALL_FORCE = "& ([scriptblock]::Create((irm https://raw.githubusercontent.com/Mykola-08/windows-debloated-canary/main/Install.ps1))) -Force -LaunchGui"

// ─── data ────────────────────────────────────────────────────────────────────

const NAV_LINKS = [
  { label: "Features", href: "#features" },
  { label: "Install",  href: "#install"  },
  { label: "Dev Tools",href: "#devtools" },
  { label: "Setup",    href: "/setup"    },
  { label: "Docs",     href: `${GITHUB}/blob/main/README.md` },
]

const STATS = [
  { value: "Dry-run first",   note: "Complete JSON plan before any change runs" },
  { value: "Full rollback",   note: "Reverse any apply run from its report" },
  { value: "Zero traces",     note: "Ephemeral by default — auto-removed on close" },
  { value: "Double-confirmed",note: "Security ops require a two-step CONFIRM prompt" },
]

const PRINCIPLES = [
  {
    n: "01",
    icon: Eye,
    title: "Preview before you touch anything",
    body: "Every run writes a complete JSON action plan — registry keys, services, scheduled tasks — before a single setting changes. Review it, share it, or diff it against a previous run.",
  },
  {
    n: "02",
    icon: FileJson,
    title: "All actions live in auditable JSON",
    body: "Nothing is hardcoded in script logic. Every change comes from a manifest you can read, edit, and version-control. No hidden one-liners, no opaque functions.",
  },
  {
    n: "03",
    icon: RotateCcw,
    title: "Roll back with one command",
    body: "Before-state is captured in every run log. Restore registry values, re-enable services, and reverse browser policies automatically — or read the manual notes for everything else.",
  },
]

const FEATURE_AREAS = [
  { icon: Lock,       label: "Privacy",         note: "Telemetry, advertising ID, activity history, location, and diagnostic data policies.",         maturity: "Beta"   },
  { icon: Sparkles,   label: "AI",              note: "Copilot, Recall, Click to Do, and AI toggles in Paint, Notepad, and Edge.",                   maturity: "Beta"   },
  { icon: Paintbrush, label: "Appearance",      note: "Dark mode, animations, transparency, lock screen, and Spotlight settings.",                   maturity: "Beta"   },
  { icon: Settings,   label: "System",          note: "Safe service and policy adjustments that don't touch protected components.",                   maturity: "Beta"   },
  { icon: Search,     label: "Start & Search",  note: "Recommendations, taskbar search box, Store suggestions, and Copilot in Search.",              maturity: "Beta"   },
  { icon: Globe,      label: "Browsers",        note: "Edge background mode, startup boost, first-run prompts, and optional browser replacement.",   maturity: "Beta"   },
  { icon: Trash2,     label: "Cleanup",         note: "Temp folders and DISM component cleanup are Stable. Storage-reclaim switches are Alpha.",     maturity: "Stable" },
  { icon: Code2,      label: "Developer",       note: "Opt-in Git, Node.js, VS Code, Cursor, Docker, PowerShell 7, and more via WinGet.",           maturity: "Alpha"  },
  { icon: Zap,        label: "Performance",     note: "High-performance power plan, startup app management, and service startup optimisation.",      maturity: "Beta"   },
  { icon: Wifi,       label: "Networking",      note: "Network privacy, mDNS policy, LLMNR and NetBIOS settings for tighter local exposure.",       maturity: "Alpha"  },
]

const MATURITY_COLORS: Record<string, string> = {
  Stable: "text-green-400 bg-green-500/10 border-green-500/20",
  Beta:   "text-amber-400 bg-amber-500/10 border-amber-500/20",
  Alpha:  "text-red-400   bg-red-500/10   border-red-500/20",
}

const GUI_CHECKS = [
  { label: "Run balanced defaults",  badge: "Stable", on: true  },
  { label: "Create restore point",   badge: "Stable", on: true  },
  { label: "Quiet Edge background",  badge: "Beta",   on: true  },
  { label: "Disable Copilot",        badge: "Beta",   on: false },
  { label: "Remove WinGet bloat",    badge: "Alpha",  on: false },
]

const CLI_CMDS = [
  {
    comment: "# Dry-run — full JSON plan, zero changes applied",
    cmd:     '.\\Invoke-WinDeepDebloat.ps1 -RunDefaults -DryRunReport "$env:TEMP\\preview.json"',
  },
  {
    comment: "# Apply balanced defaults with a restore point",
    cmd:     ".\\Invoke-WinDeepDebloat.ps1 -RunDefaults -RestorePoint",
  },
  {
    comment: "# Install developer tools (Git, Node, VS Code, Cursor …)",
    cmd:     ".\\Invoke-WinDeepDebloat.ps1 -InstallDevApps",
  },
  {
    comment: "# Roll back from a previous apply run",
    cmd:     '.\\Invoke-WinDeepDebloat.ps1 -Rollback "$env:ProgramData\\WinDeepDebloat\\Logs\\run-*.json"',
  },
]

type DevTool = { name: string; id: string; on: boolean; category: string }
const DEV_TOOLS: DevTool[] = [
  { name: "Git",              id: "Git.Git",                   on: true,  category: "Core"     },
  { name: "Node.js LTS",      id: "OpenJS.NodeJS.LTS",         on: true,  category: "Core"     },
  { name: "Python 3.13",      id: "Python.Python.3.13",        on: true,  category: "Core"     },
  { name: "GitHub CLI",       id: "GitHub.cli",                on: true,  category: "Core"     },
  { name: "VS Code",          id: "Microsoft.VisualStudioCode",on: true,  category: "Editors"  },
  { name: "Cursor",           id: "Anysphere.Cursor",          on: true,  category: "Editors"  },
  { name: "Windows Terminal", id: "Microsoft.WindowsTerminal", on: true,  category: "Terminal" },
  { name: "PowerShell 7",     id: "Microsoft.PowerShell",      on: true,  category: "Terminal" },
  { name: "Oh My Posh",       id: "JanDeLaune.OhMyPosh",       on: false, category: "Terminal" },
  { name: "Codex CLI",        id: "@openai/codex (npm)",       on: true,  category: "AI"       },
  { name: "Claude Desktop",   id: "Anthropic.Claude",          on: false, category: "AI"       },
  { name: "Docker Desktop",   id: "Docker.DockerDesktop",      on: false, category: "Infra"    },
  { name: "Azure CLI",        id: "Microsoft.AzureCLI",        on: false, category: "Infra"    },
  { name: "Postman",          id: "Postman.Postman",           on: false, category: "Tools"    },
  { name: "GitHub Desktop",   id: "GitHub.GitHubDesktop",      on: false, category: "Tools"    },
  { name: "Rust (rustup)",    id: "Rustlang.Rustup",           on: false, category: "Languages"},
  { name: "Go",               id: "GoLang.Go",                 on: false, category: "Languages"},
]

const DEV_CATEGORIES = ["Core", "Editors", "Terminal", "AI", "Infra", "Tools", "Languages"] as const

// ─── page ────────────────────────────────────────────────────────────────────

export default function Home() {
  return (
    <div className="min-h-screen bg-black text-white">

      {/* ── NAV ──────────────────────────────────────────────────────────── */}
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
            {NAV_LINKS.map(({ label, href }) => (
              <Link
                key={label}
                href={href}
                className="text-sm text-zinc-400 hover:text-white transition-colors px-3 py-1.5 rounded-md hover:bg-white/5 hidden sm:block"
              >
                {label}
              </Link>
            ))}
            <Link
              href={GITHUB}
              className="flex items-center gap-1.5 text-sm text-zinc-400 hover:text-white transition-colors px-3 py-1.5 rounded-md hover:bg-white/5"
            >
              <Github className="w-4 h-4" />
              <span className="hidden sm:inline">GitHub</span>
            </Link>
            <a
              href={RAW_INSTALL}
              download="Install.ps1"
              className="ml-1 flex items-center gap-1.5 text-sm font-medium bg-[#0078D4] hover:bg-[#106EBE] active:bg-[#005A9E] text-white px-4 py-1.5 rounded-md transition-colors"
            >
              <Download className="w-3.5 h-3.5" />
              <span>Download</span>
            </a>
          </nav>
        </div>
      </header>

      {/* ── HERO ─────────────────────────────────────────────────────────── */}
      <section id="hero" className="relative pt-36 pb-24 px-6 overflow-hidden">

        <div
          aria-hidden
          className="pointer-events-none absolute inset-0 opacity-[0.03]"
          style={{
            backgroundImage:
              "linear-gradient(#fff 1px,transparent 1px),linear-gradient(90deg,#fff 1px,transparent 1px)",
            backgroundSize: "64px 64px",
          }}
        />
        <div aria-hidden className="pointer-events-none absolute -top-32 left-1/2 -translate-x-1/2 w-[700px] h-[400px] rounded-full bg-[#0078D4]/8 blur-[140px]" />

        <div className="relative max-w-4xl mx-auto">

          <div className="inline-flex items-center gap-2 mb-8 border border-zinc-800 bg-zinc-950 rounded-full pl-2.5 pr-4 py-1.5">
            <span className="w-1.5 h-1.5 rounded-full bg-amber-400 animate-pulse" />
            <span className="text-xs font-mono text-zinc-500">Canary v0.2.0</span>
            <span className="w-px h-3 bg-zinc-800" />
            <span className="text-xs font-mono text-zinc-600">Windows 10 / 11</span>
          </div>

          <h1 className="text-[clamp(2.8rem,8vw,5rem)] font-bold tracking-tight leading-[1.04] mb-6">
            Debloat Windows.
            <br />
            <span className="text-zinc-500">The right way.</span>
          </h1>

          <p className="text-lg sm:text-xl text-zinc-400 max-w-xl leading-relaxed mb-10">
            See every planned change before it runs. Roll back anything.
            Ephemeral by default — no permanent traces unless you ask.{" "}
            <span className="text-zinc-200 font-medium">Open-source JSON manifests</span>{" "}
            and a native Windows GUI.
          </p>

          <div className="flex flex-wrap items-center gap-3 mb-12">
            <a
              href={RAW_INSTALL}
              download="Install.ps1"
              className="inline-flex items-center gap-2 bg-white text-black hover:bg-zinc-100 active:bg-zinc-200 px-5 py-2.5 rounded-lg text-sm font-semibold transition-colors"
            >
              <Download className="w-4 h-4" />
              Download installer
            </a>
            <Link
              href="/setup"
              className="inline-flex items-center gap-2 border border-[#0078D4]/50 text-[#0078D4] hover:border-[#0078D4] hover:bg-[#0078D4]/8 px-5 py-2.5 rounded-lg text-sm font-medium transition-colors"
            >
              <Settings className="w-4 h-4" />
              Build your command
            </Link>
            <a
              href="#install"
              className="inline-flex items-center gap-2 border border-zinc-800 text-zinc-300 hover:border-zinc-600 hover:text-white px-5 py-2.5 rounded-lg text-sm font-medium transition-colors"
            >
              <Terminal className="w-4 h-4" />
              One-liner install
            </a>
            <Link
              href={GITHUB}
              className="inline-flex items-center gap-2 text-zinc-500 hover:text-zinc-300 px-4 py-2.5 text-sm font-medium transition-colors"
            >
              <Github className="w-4 h-4" />
              GitHub
            </Link>
          </div>

          {/* terminal hero */}
          <div className="rounded-2xl border border-zinc-800 bg-zinc-950 overflow-hidden shadow-2xl shadow-black/60">
            <div className="flex items-center gap-2 px-5 py-3 border-b border-zinc-800/80">
              <div className="flex gap-1.5">
                {["bg-zinc-700","bg-zinc-700","bg-zinc-700"].map((c,i) => (
                  <span key={i} className={`w-3 h-3 rounded-full ${c}`} />
                ))}
              </div>
              <span className="ml-1.5 text-xs text-zinc-500 font-mono">PowerShell — Administrator</span>
            </div>

            <div className="flex items-center gap-3 px-5 py-4 border-b border-zinc-800/40">
              <span className="font-mono text-sm text-zinc-600 select-none shrink-0">PS C:\&gt;</span>
              <span className="font-mono text-sm text-zinc-200 flex-1 break-all">{INSTALL_CMD}</span>
              <CopyButton text={INSTALL_CMD} />
            </div>

            <div className="px-5 py-4 font-mono text-xs leading-7 text-zinc-500 space-y-0.5 select-none">
              <p><span className="text-green-400">[OK] </span> Windows 11 build 22631 — supported.</p>
              <p><span className="text-green-400">[OK] </span> PowerShell 5.1 — OK.</p>
              <p><span className="text-yellow-400">[!!!]</span> Mode: Ephemeral — files removed when terminal closes.</p>
              <p><span className="text-[#0078D4]">[ &gt; ]</span> Cloning repository (branch: main)…</p>
              <p><span className="text-green-400">[OK] </span> Cloned to: C:\Temp\WDC-20260524-120000</p>
              <p><span className="text-green-400">[OK] </span> Auto-cleanup registered — files removed on terminal close.</p>
              <p><span className="text-green-400">[OK] </span> Verified — all scripts present.</p>
              <p className="pt-1 text-zinc-600">Launch the GUI now? [Y/n] <span className="animate-pulse">_</span></p>
            </div>
          </div>

          <p className="mt-4 text-xs text-zinc-700">
            Run in an <strong className="text-zinc-600">elevated</strong> PowerShell.
            Files land in <code className="text-zinc-600">%TEMP%</code> and delete automatically on close.
            Add <code className="text-zinc-600">-Persistent</code> to keep a permanent installation.
          </p>
        </div>
      </section>

      {/* ── TRUST STRIP ──────────────────────────────────────────────────── */}
      <div className="border-y border-zinc-900 bg-zinc-950/40">
        <div className="max-w-5xl mx-auto px-6 py-6 grid grid-cols-2 md:grid-cols-4 gap-6">
          {STATS.map(({ value, note }) => (
            <div key={value} className="text-center md:text-left">
              <p className="text-sm font-semibold text-white mb-0.5">{value}</p>
              <p className="text-xs text-zinc-600">{note}</p>
            </div>
          ))}
        </div>
      </div>

      {/* ── HOW IT WORKS ─────────────────────────────────────────────────── */}
      <section id="how" className="py-24 px-6 border-b border-zinc-900">
        <div className="max-w-5xl mx-auto">
          <p className="text-xs font-mono uppercase tracking-[0.15em] text-zinc-600 mb-4">How it works</p>
          <h2 className="text-3xl sm:text-4xl font-bold tracking-tight mb-16">Three rules, no exceptions.</h2>

          <div className="grid grid-cols-1 md:grid-cols-3 gap-8">
            {PRINCIPLES.map(({ n, icon: Icon, title, body }) => (
              <div key={n} className="group">
                <div className="flex items-start gap-4 mb-5">
                  <span className="text-4xl font-black text-zinc-800 group-hover:text-zinc-700 transition-colors leading-none select-none tabular-nums">
                    {n}
                  </span>
                  <div className="w-9 h-9 rounded-xl bg-[#0078D4]/10 border border-[#0078D4]/20 flex items-center justify-center shrink-0 mt-0.5 group-hover:bg-[#0078D4]/15 transition-colors">
                    <Icon className="w-4 h-4 text-[#0078D4]" />
                  </div>
                </div>
                <h3 className="font-semibold text-white mb-3 leading-snug">{title}</h3>
                <p className="text-sm text-zinc-500 leading-relaxed">{body}</p>
              </div>
            ))}
          </div>
        </div>
      </section>

      {/* ── GUI + CLI ─────────────────────────────────────────────────────── */}
      <section id="interface" className="py-24 px-6 border-b border-zinc-900">
        <div className="max-w-5xl mx-auto">
          <p className="text-xs font-mono uppercase tracking-[0.15em] text-zinc-600 mb-4">Two ways to run it</p>
          <h2 className="text-3xl sm:text-4xl font-bold tracking-tight mb-4">Native GUI. Full CLI. Same engine.</h2>
          <p className="text-zinc-500 mb-12 max-w-xl">
            The GUI generates the exact PowerShell command it&apos;ll run and shows it to you before anything happens.
            Power users can skip straight to the terminal.
          </p>

          <div className="grid grid-cols-1 lg:grid-cols-2 gap-6 items-start">

            {/* GUI mockup */}
            <div className="rounded-2xl border border-zinc-800 bg-zinc-950 overflow-hidden">
              <div className="flex items-center gap-2 px-4 py-3 border-b border-zinc-800 bg-zinc-900/60">
                <div className="flex gap-1.5">
                  {[0,1,2].map(i => <span key={i} className="w-2.5 h-2.5 rounded-full bg-zinc-700" />)}
                </div>
                <span className="ml-2 text-xs text-zinc-400">Windows Debloated Canary</span>
                <span className="ml-1.5 text-[10px] font-semibold bg-amber-500/10 text-amber-400 border border-amber-500/20 px-1.5 py-0.5 rounded">CANARY</span>
              </div>
              <div className="flex text-xs border-b border-zinc-800 text-zinc-600 select-none">
                {["Run","Feature Status","Fix Issues","Safety Notes"].map((t,i) => (
                  <span
                    key={t}
                    className={`px-4 py-2.5 ${i===0 ? "text-white border-b-2 border-[#0078D4]" : "hover:text-zinc-400"}`}
                  >
                    {t}
                  </span>
                ))}
              </div>
              <div className="p-5 space-y-3">
                <div className="flex items-center gap-2 text-[11px]">
                  <span className="text-zinc-600">Profile</span>
                  <span className="border border-zinc-700 rounded px-2 py-0.5 text-white font-mono">Balanced ▾</span>
                </div>
                <div className="space-y-2">
                  {GUI_CHECKS.map(({ label, badge, on }) => (
                    <div key={label} className="flex items-center gap-2.5 text-[11px]">
                      <span className={`w-3.5 h-3.5 rounded border flex items-center justify-center shrink-0 ${on ? "bg-[#0078D4] border-[#0078D4]" : "border-zinc-600 bg-transparent"}`}>
                        {on && <CheckSquare className="w-3 h-3 text-white" />}
                      </span>
                      <span className={on ? "text-white" : "text-zinc-600"}>{label}</span>
                      <span className={`ml-auto text-[9px] font-semibold border rounded px-1.5 py-0.5 ${MATURITY_COLORS[badge]}`}>{badge}</span>
                    </div>
                  ))}
                </div>
                <div className="mt-2 rounded-lg bg-black border border-zinc-800/50 p-3 font-mono text-[10px] text-zinc-500 leading-5 break-all">
                  powershell.exe -File Invoke-WinDeepDebloat.ps1{" "}
                  -Profile Balanced -RunDefaults -RestorePoint{" "}
                  -DisableEdgeBackground -DisableEdgePrompts{" "}
                  -DryRunReport $env:TEMP\wdc-preview.json
                </div>
              </div>
              <div className="flex items-center gap-2 px-5 py-3 border-t border-zinc-800 bg-zinc-900/40 select-none">
                <span className="w-2 h-2 rounded-full bg-green-400 shrink-0" />
                <span className="text-[10px] text-zinc-600 flex-1 truncate">Ready — run a dry-run preview first.</span>
                <span className="text-[10px] font-semibold bg-[#0078D4] text-white px-3 py-1.5 rounded shrink-0">▶ Preview dry run</span>
                <span className="text-[10px] border border-zinc-700 text-zinc-400 px-3 py-1.5 rounded shrink-0">⚡ Apply</span>
              </div>
            </div>

            {/* CLI panel */}
            <div className="rounded-2xl border border-zinc-800 bg-zinc-950 overflow-hidden">
              <div className="flex items-center gap-2 px-5 py-3 border-b border-zinc-800">
                <div className="flex gap-1.5">
                  {[0,1,2].map(i => <span key={i} className="w-2.5 h-2.5 rounded-full bg-zinc-700" />)}
                </div>
                <span className="ml-1.5 text-xs text-zinc-500 font-mono">Invoke-WinDeepDebloat.ps1</span>
              </div>
              <div className="p-5 space-y-5">
                {CLI_CMDS.map(({ comment, cmd }) => (
                  <div key={comment} className="group">
                    <p className="font-mono text-xs text-zinc-700 mb-1.5">{comment}</p>
                    <div className="flex items-start gap-3">
                      <code className="font-mono text-[13px] text-zinc-200 flex-1 leading-relaxed break-all">{cmd}</code>
                      <CopyButton text={cmd} className="opacity-0 group-hover:opacity-100 transition-opacity shrink-0 mt-0.5" />
                    </div>
                  </div>
                ))}
              </div>
              <div className="px-5 py-4 border-t border-zinc-800 bg-zinc-900/30">
                <p className="text-xs text-zinc-600">
                  The GUI shows the generated command in real time. Copy it, modify it, or run it directly.{" "}
                  <Link href={`${GITHUB}/blob/main/README.md`} className="text-zinc-500 hover:text-white underline underline-offset-2 transition-colors">
                    Full CLI reference →
                  </Link>
                </p>
              </div>
            </div>
          </div>
        </div>
      </section>

      {/* ── FEATURES ──────────────────────────────────────────────────────── */}
      <section id="features" className="py-24 px-6 border-b border-zinc-900">
        <div className="max-w-5xl mx-auto">
          <p className="text-xs font-mono uppercase tracking-[0.15em] text-zinc-600 mb-4">Feature areas</p>
          <h2 className="text-3xl sm:text-4xl font-bold tracking-tight mb-4">What gets cleaned up</h2>
          <p className="text-zinc-500 mb-4 max-w-xl">
            Every area is tagged Stable, Beta, or Alpha. Alpha features are opt-in and recommended for disposable VMs first.
          </p>

          <div className="flex flex-wrap gap-2 mb-10">
            {[
              { l: "Stable",     c: MATURITY_COLORS.Stable, d: "bg-green-400" },
              { l: "Beta",       c: MATURITY_COLORS.Beta,   d: "bg-amber-400" },
              { l: "Alpha",      c: MATURITY_COLORS.Alpha,  d: "bg-red-400"   },
              { l: "Unreleased", c: "text-zinc-500 bg-zinc-900/50 border-zinc-800", d: "bg-zinc-600" },
            ].map(({ l, c, d }) => (
              <span key={l} className={`inline-flex items-center gap-1.5 border rounded-full px-2.5 py-1 text-xs font-semibold ${c}`}>
                <span className={`w-1.5 h-1.5 rounded-full ${d}`} />
                {l}
              </span>
            ))}
          </div>

          <div className="grid grid-cols-1 sm:grid-cols-2 gap-3">
            {FEATURE_AREAS.map(({ icon: Icon, label, note, maturity }) => (
              <div
                key={label}
                className="group flex items-start gap-4 border border-zinc-900 rounded-xl p-5 hover:border-zinc-700 hover:bg-zinc-950 transition-all duration-150 cursor-default"
              >
                <div className="w-9 h-9 rounded-xl bg-zinc-900 flex items-center justify-center shrink-0 mt-0.5 group-hover:bg-zinc-800 transition-colors">
                  <Icon className="w-4 h-4 text-zinc-500 group-hover:text-white transition-colors" />
                </div>
                <div className="flex-1 min-w-0">
                  <div className="flex items-center gap-2 mb-1">
                    <p className="text-sm font-semibold text-white">{label}</p>
                    <span className={`text-[10px] font-semibold border rounded-full px-1.5 py-0.5 leading-none ${MATURITY_COLORS[maturity]}`}>
                      {maturity}
                    </span>
                  </div>
                  <p className="text-xs text-zinc-600 group-hover:text-zinc-500 transition-colors leading-relaxed">{note}</p>
                </div>
              </div>
            ))}
          </div>
        </div>
      </section>

      {/* ── DEVELOPER TOOLS ───────────────────────────────────────────────── */}
      <section id="devtools" className="py-24 px-6 border-b border-zinc-900">
        <div className="max-w-5xl mx-auto">
          <p className="text-xs font-mono uppercase tracking-[0.15em] text-zinc-600 mb-4">Developer setup</p>
          <h2 className="text-3xl sm:text-4xl font-bold tracking-tight mb-4">Bootstrap a dev machine in minutes</h2>
          <p className="text-zinc-500 mb-10 max-w-xl">
            One command installs a curated set of developer tools via WinGet. Toggle individual
            packages on or off — everything is opt-in and runs from the manifest.
          </p>

          <div className="rounded-2xl border border-zinc-800 bg-zinc-950 overflow-hidden mb-6">
            <div className="flex items-center justify-between px-5 py-3 border-b border-zinc-800">
              <div className="flex items-center gap-2">
                <Package className="w-4 h-4 text-[#0078D4]" />
                <span className="text-sm font-semibold">Install developer tools</span>
              </div>
              <span className="text-xs text-zinc-600">via WinGet · opt-in per package</span>
            </div>
            <div className="flex items-center gap-3 px-5 py-4 border-b border-zinc-800/50">
              <span className="font-mono text-sm text-zinc-600 select-none shrink-0">PS&gt;</span>
              <code className="font-mono text-sm text-zinc-200 flex-1 break-all">.\\Invoke-WinDeepDebloat.ps1 -InstallDevApps</code>
              <CopyButton text=".\\Invoke-WinDeepDebloat.ps1 -InstallDevApps" variant="outline" label="Copy" className="shrink-0" />
            </div>

            <div className="p-5">
              {DEV_CATEGORIES.map(cat => {
                const tools = DEV_TOOLS.filter(t => t.category === cat)
                if (!tools.length) return null
                return (
                  <div key={cat} className="mb-5 last:mb-0">
                    <p className="text-[10px] font-mono uppercase tracking-[0.12em] text-zinc-600 mb-2.5">{cat}</p>
                    <div className="grid grid-cols-1 sm:grid-cols-2 gap-1.5">
                      {tools.map(({ name, id, on }) => (
                        <div key={id} className="flex items-center gap-2.5 text-[11px]">
                          <span className={`w-3.5 h-3.5 rounded border flex items-center justify-center shrink-0 ${on ? "bg-[#0078D4] border-[#0078D4]" : "border-zinc-700 bg-transparent"}`}>
                            {on && <CheckSquare className="w-2.5 h-2.5 text-white" />}
                          </span>
                          <span className={on ? "text-white font-medium" : "text-zinc-500"}>{name}</span>
                          <span className="ml-auto font-mono text-[9px] text-zinc-700 truncate max-w-[120px]">{id}</span>
                        </div>
                      ))}
                    </div>
                  </div>
                )
              })}
            </div>

            <div className="px-5 py-3 border-t border-zinc-800 bg-zinc-900/30">
              <p className="text-xs text-zinc-600">
                Checked packages install by default. Edit{" "}
                <code className="text-zinc-500">config/dev-apps.json</code> to add or remove entries.{" "}
                <Link href={`${GITHUB}/blob/main/config/dev-apps.json`} className="text-zinc-500 hover:text-white underline underline-offset-2 transition-colors">
                  View manifest →
                </Link>
              </p>
            </div>
          </div>
        </div>
      </section>

      {/* ── INSTALL ───────────────────────────────────────────────────────── */}
      <section id="install" className="py-24 px-6 border-b border-zinc-900">
        <div className="max-w-5xl mx-auto">
          <p className="text-xs font-mono uppercase tracking-[0.15em] text-zinc-600 mb-4">Install</p>
          <h2 className="text-3xl sm:text-4xl font-bold tracking-tight mb-4">Get started in one command</h2>
          <p className="text-zinc-500 mb-12 max-w-lg">
            The installer checks prerequisites, downloads the latest release, verifies all scripts,
            and can launch the GUI. By default it leaves no permanent traces.
          </p>

          {/* ephemeral — primary */}
          <div className="rounded-2xl border border-zinc-800 bg-zinc-950 overflow-hidden mb-4">
            <div className="flex items-center justify-between px-5 py-3 border-b border-zinc-800">
              <div className="flex items-center gap-2">
                <Terminal className="w-4 h-4 text-[#0078D4]" />
                <span className="text-sm font-semibold">Ephemeral one-liner</span>
                <span className="text-[10px] font-semibold bg-[#0078D4]/10 text-[#0078D4] border border-[#0078D4]/20 px-2 py-0.5 rounded-full ml-1">
                  Recommended
                </span>
              </div>
              <span className="text-xs text-zinc-600">Files auto-deleted on terminal close</span>
            </div>
            <div className="flex items-center gap-4 px-5 py-5">
              <span className="font-mono text-sm text-zinc-600 select-none shrink-0">PS&gt;</span>
              <code className="font-mono text-sm text-zinc-200 flex-1 break-all">{INSTALL_CMD}</code>
              <CopyButton text={INSTALL_CMD} variant="outline" label="Copy" className="shrink-0" />
            </div>
          </div>

          {/* secondary options */}
          <div className="grid grid-cols-1 sm:grid-cols-3 gap-4 mb-4">

            {/* persistent */}
            <div className="border border-zinc-900 rounded-xl p-5">
              <div className="flex items-center gap-2 mb-2">
                <Cpu className="w-4 h-4 text-zinc-500" />
                <span className="text-sm font-semibold">Persistent install</span>
              </div>
              <p className="text-xs text-zinc-600 mb-4 leading-relaxed">
                Keeps files in <code>%USERPROFILE%\WindowsDebloatedCanary</code> after the terminal closes.
              </p>
              <div className="flex items-center gap-2 bg-black rounded-lg px-3 py-2 border border-zinc-900">
                <code className="font-mono text-[10px] text-zinc-400 flex-1 truncate">{INSTALL_PERSISTENT}</code>
                <CopyButton text={INSTALL_PERSISTENT} className="shrink-0" />
              </div>
            </div>

            {/* download */}
            <div className="border border-zinc-900 rounded-xl p-5">
              <div className="flex items-center gap-2 mb-2">
                <Download className="w-4 h-4 text-zinc-500" />
                <span className="text-sm font-semibold">Direct download</span>
              </div>
              <p className="text-xs text-zinc-600 mb-4 leading-relaxed">
                Download and inspect the script before running it. No blind execution.
              </p>
              <div className="flex gap-2">
                <a
                  href={RAW_INSTALL}
                  download="Install.ps1"
                  className="flex-1 flex items-center justify-center gap-1.5 text-xs text-zinc-300 border border-zinc-700 rounded-lg px-3 py-2 hover:border-zinc-500 hover:text-white transition-colors"
                >
                  <Download className="w-3 h-3" />
                  Install.ps1
                </a>
                <a
                  href={ZIP_URL}
                  className="flex-1 flex items-center justify-center gap-1.5 text-xs text-zinc-500 border border-zinc-800 rounded-lg px-3 py-2 hover:border-zinc-600 hover:text-zinc-300 transition-colors"
                >
                  <Download className="w-3 h-3" />
                  ZIP archive
                </a>
              </div>
            </div>

            {/* clone */}
            <div className="border border-zinc-900 rounded-xl p-5">
              <div className="flex items-center gap-2 mb-2">
                <Github className="w-4 h-4 text-zinc-500" />
                <span className="text-sm font-semibold">Clone &amp; run</span>
              </div>
              <p className="text-xs text-zinc-600 mb-4 leading-relaxed">
                Clone the repo and run scripts directly. Best for contributors.
              </p>
              <div className="flex items-center gap-2 bg-black rounded-lg px-3 py-2 border border-zinc-900">
                <code className="font-mono text-xs text-zinc-400 flex-1 truncate">{CLONE_CMD}</code>
                <CopyButton text={CLONE_CMD} className="shrink-0" />
              </div>
            </div>
          </div>

          {/* force / advanced */}
          <div className="border border-amber-900/20 bg-amber-950/5 rounded-xl p-5">
            <div className="flex items-start gap-3">
              <AlertTriangle className="w-4 h-4 text-amber-500 mt-0.5 shrink-0" />
              <div className="flex-1 min-w-0">
                <p className="text-sm font-semibold text-amber-400 mb-1">Advanced: bypass security confirmations</p>
                <p className="text-xs text-zinc-600 mb-3 leading-relaxed">
                  By default, security-sensitive operations (driver changes, policy edits) require a two-step{" "}
                  <code className="text-zinc-500">CONFIRM</code> prompt. Pass{" "}
                  <code className="text-zinc-400 font-semibold">-Force</code> to skip prompts in scripted or
                  automated environments. Only use this if you know exactly what will run.
                </p>
                <div className="flex items-center gap-2 bg-black rounded-lg px-3 py-2 border border-zinc-900">
                  <code className="font-mono text-[10px] text-zinc-400 flex-1 truncate">{INSTALL_FORCE}</code>
                  <CopyButton text={INSTALL_FORCE} className="shrink-0" />
                </div>
              </div>
            </div>
          </div>
        </div>
      </section>

      {/* ── SAFETY ────────────────────────────────────────────────────────── */}
      <section id="safety" className="py-24 px-6 border-b border-zinc-900">
        <div className="max-w-5xl mx-auto">
          <p className="text-xs font-mono uppercase tracking-[0.15em] text-zinc-600 mb-4">Safety</p>
          <h2 className="text-3xl sm:text-4xl font-bold tracking-tight mb-12">Built to not break your machine.</h2>

          <div className="grid grid-cols-1 md:grid-cols-2 gap-5 mb-5">
            <div className="border border-amber-900/30 bg-amber-950/8 rounded-2xl p-7">
              <div className="flex items-center gap-3 mb-5">
                <div className="w-9 h-9 rounded-xl bg-amber-500/10 border border-amber-500/20 flex items-center justify-center">
                  <Shield className="w-4 h-4 text-amber-400" />
                </div>
                <div>
                  <p className="text-sm font-semibold text-white">Canary build</p>
                  <p className="text-xs text-zinc-600">Alpha and Beta features are experimental</p>
                </div>
              </div>
              <ul className="space-y-2.5 text-sm text-zinc-400">
                {[
                  "Always run a dry-run preview before applying.",
                  "Create a System Restore point before any apply run.",
                  "Test Alpha features on a disposable VM first.",
                  "The GUI shows a confirmation dialog before Apply.",
                  "Security-sensitive ops require typing CONFIRM (two steps).",
                ].map(item => (
                  <li key={item} className="flex items-start gap-2.5">
                    <span className="w-1 h-1 rounded-full bg-amber-500/60 mt-2 shrink-0" />
                    <span>{item}</span>
                  </li>
                ))}
              </ul>
            </div>

            <div className="border border-zinc-800 rounded-2xl p-7">
              <div className="flex items-center gap-3 mb-5">
                <div className="w-9 h-9 rounded-xl bg-zinc-800 flex items-center justify-center">
                  <Lock className="w-4 h-4 text-zinc-400" />
                </div>
                <div>
                  <p className="text-sm font-semibold text-white">Always protected</p>
                  <p className="text-xs text-zinc-600">Hardcoded — no manifest action can touch these</p>
                </div>
              </div>
              <div className="flex flex-wrap gap-1.5">
                {[
                  "Defender","Firewall","Windows Update","WinGet",
                  "BITS","Activation","Recovery","Drivers",
                  "Networking","Audio","Input","Bluetooth","Biometrics","Printing",
                ].map(item => (
                  <span
                    key={item}
                    className="text-xs text-zinc-500 bg-zinc-900 border border-zinc-800 rounded-md px-2.5 py-1"
                  >
                    {item}
                  </span>
                ))}
              </div>
            </div>
          </div>

          {/* double-confirm callout */}
          <div className="border border-[#0078D4]/20 bg-[#0078D4]/5 rounded-2xl p-7">
            <div className="flex items-center gap-3 mb-5">
              <div className="w-9 h-9 rounded-xl bg-[#0078D4]/10 border border-[#0078D4]/20 flex items-center justify-center">
                <ShieldCheck className="w-4 h-4 text-[#0078D4]" />
              </div>
              <div>
                <p className="text-sm font-semibold text-white">Two-step confirmation for sensitive changes</p>
                <p className="text-xs text-zinc-600">Security, driver, and policy operations require an explicit double prompt</p>
              </div>
            </div>
            <div className="grid grid-cols-1 sm:grid-cols-3 gap-4 font-mono text-xs">
              <div className="bg-black/40 rounded-xl p-4 border border-zinc-800">
                <p className="text-zinc-600 mb-1">Step 1</p>
                <p className="text-zinc-300">Proceed? <span className="text-yellow-400">[yes/no]</span></p>
              </div>
              <div className="bg-black/40 rounded-xl p-4 border border-zinc-800">
                <p className="text-zinc-600 mb-1">Step 2</p>
                <p className="text-zinc-300">Type <span className="text-green-400 font-bold">CONFIRM</span> to proceed</p>
              </div>
              <div className="bg-black/40 rounded-xl p-4 border border-zinc-800">
                <p className="text-zinc-600 mb-1">Bypass (advanced)</p>
                <p className="text-zinc-300">Run with <span className="text-amber-400">-Force</span> flag</p>
              </div>
            </div>
          </div>
        </div>
      </section>

      {/* ── FOOTER ────────────────────────────────────────────────────────── */}
      <footer className="py-14 px-6">
        <div className="max-w-5xl mx-auto flex flex-col md:flex-row items-start md:items-center justify-between gap-8">
          <div>
            <div className="flex items-center gap-2.5 mb-2">
              <span className="w-5 h-5 rounded-[4px] bg-[#0078D4] flex items-center justify-center text-[9px] font-black text-white leading-none">
                W
              </span>
              <span className="text-sm font-semibold">Windows Debloated Canary</span>
            </div>
            <p className="text-xs text-zinc-700 max-w-xs leading-relaxed">
              MIT License · Built on{" "}
              <a
                href="https://github.com/Raphire/Win11Debloat"
                className="text-zinc-600 hover:text-zinc-400 underline underline-offset-2 transition-colors"
              >
                Win11Debloat
              </a>{" "}
              by Raphire · Windows 10 / 11
            </p>
          </div>

          <nav className="flex flex-wrap gap-x-5 gap-y-2 text-sm text-zinc-600">
            {[
              { l: "GitHub",       h: GITHUB },
              { l: "Docs",         h: `${GITHUB}/blob/main/README.md` },
              { l: "Contributing", h: `${GITHUB}/blob/main/CONTRIBUTING.md` },
              { l: "Issues",       h: `${GITHUB}/issues` },
              { l: "Security",     h: `${GITHUB}/blob/main/SECURITY.md` },
              { l: "License",      h: `${GITHUB}/blob/main/LICENSE` },
            ].map(({ l, h }) => (
              <a key={l} href={h} className="hover:text-white transition-colors">
                {l}
              </a>
            ))}
          </nav>
        </div>
      </footer>

    </div>
  )
}
