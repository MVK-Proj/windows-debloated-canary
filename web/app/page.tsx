import Link from "next/link"
import {
  Eye,
  FileJson,
  RotateCcw,
  Shield,
  Download,
  Github,
  Terminal,
  Cpu,
  Lock,
  Paintbrush,
  MonitorSpeaker,
  Globe,
  Trash2,
  GitBranch,
  LayoutGrid,
} from "lucide-react"
import { CopyButton } from "@/components/copy-button"

const GITHUB = "https://github.com/Mykola-08/windows-debloated-canary"
const RAW_INSTALLER = "https://raw.githubusercontent.com/Mykola-08/windows-debloated-canary/main/Install.ps1"
const INSTALL_CMD = "irm https://raw.githubusercontent.com/Mykola-08/windows-debloated-canary/main/Install.ps1 | iex"

const PRINCIPLES = [
  {
    icon: Eye,
    title: "Dry-run first",
    body: "Every run writes a full JSON action plan before changing a single setting. See exactly what will happen — and why — before committing.",
  },
  {
    icon: FileJson,
    title: "Manifest-driven",
    body: "All actions come from auditable JSON manifests. Registry edits, service changes, scheduled tasks — everything is readable and reviewable.",
  },
  {
    icon: RotateCcw,
    title: "Rollback always",
    body: "Before-state is captured in every run log. Roll back registry keys, services, and policies automatically from that report.",
  },
]

const FEATURE_AREAS = [
  { icon: Lock,          label: "Privacy",      note: "Telemetry · Advertising ID · Location · Activity history" },
  { icon: Cpu,           label: "AI",           note: "Copilot · Recall · Click to Do · Paint / Notepad AI" },
  { icon: Paintbrush,    label: "Appearance",   note: "Dark mode · Animations · Transparency · Lock screen" },
  { icon: MonitorSpeaker,label: "System",       note: "Services · Policies · Startup entries" },
  { icon: LayoutGrid,    label: "Start & Search",note: "Recommendations · Taskbar search · Store suggestions" },
  { icon: Globe,         label: "Browsers",     note: "Edge tweaks · Background mode · Replacement install" },
  { icon: Trash2,        label: "Cleanup",      note: "Temp files · DISM component cleanup · Windows.old" },
  { icon: GitBranch,     label: "Developer",    note: "Git · Node.js · VS Code · Cursor · GitHub CLI" },
]

const MATURITY = [
  { label: "Stable", color: "text-green-400", bg: "bg-green-500/10 border-green-500/20", dot: "bg-green-400" },
  { label: "Beta",   color: "text-amber-400", bg: "bg-amber-500/10 border-amber-500/20",  dot: "bg-amber-400" },
  { label: "Alpha",  color: "text-red-400",   bg: "bg-red-500/10 border-red-500/20",      dot: "bg-red-400"   },
]

const CLI_SNIPPETS = [
  { comment: "# Dry-run — writes a JSON plan, zero changes", cmd: `.\\Invoke-WinDeepDebloat.ps1 -RunDefaults -DryRunReport "$env:TEMP\\preview.json"` },
  { comment: "# Apply balanced defaults with a restore point", cmd: `.\\Invoke-WinDeepDebloat.ps1 -RunDefaults -RestorePoint` },
  { comment: "# List every feature with its maturity label", cmd: `.\\Invoke-WinDeepDebloat.ps1 -ListStatus` },
  { comment: "# Roll back from a previous run report", cmd: `.\\Invoke-WinDeepDebloat.ps1 -Rollback "$env:ProgramData\\WinDeepDebloat\\Logs\\run-*.json"` },
]

export default function Home() {
  return (
    <div className="min-h-screen bg-black text-white selection:bg-[#0078D4]/20">

      {/* ── NAV ── */}
      <header className="fixed top-0 inset-x-0 z-50 border-b border-zinc-900 bg-black/80 backdrop-blur-md">
        <div className="max-w-6xl mx-auto px-6 h-14 flex items-center justify-between">
          <Link href="/" className="flex items-center gap-2.5 text-sm font-semibold tracking-tight">
            <span className="w-6 h-6 rounded bg-[#0078D4] flex items-center justify-center text-xs font-bold text-white leading-none select-none">
              W
            </span>
            <span className="hidden sm:inline">Windows Debloated Canary</span>
            <span className="sm:hidden">WDC</span>
          </Link>

          <nav className="flex items-center gap-1">
            <Link
              href={`${GITHUB}/blob/main/README.md`}
              className="text-sm text-zinc-400 hover:text-white transition-colors px-3 py-1.5 rounded-md hover:bg-zinc-900"
            >
              Docs
            </Link>
            <Link
              href={`${GITHUB}/blob/main/CONTRIBUTING.md`}
              className="text-sm text-zinc-400 hover:text-white transition-colors px-3 py-1.5 rounded-md hover:bg-zinc-900"
            >
              Contribute
            </Link>
            <Link
              href={GITHUB}
              className="text-sm text-zinc-400 hover:text-white transition-colors px-3 py-1.5 rounded-md hover:bg-zinc-900 flex items-center gap-1.5"
            >
              <Github className="w-4 h-4" />
              <span className="hidden sm:inline">GitHub</span>
            </Link>
            <a
              href={RAW_INSTALLER}
              download="Install.ps1"
              className="ml-2 text-sm bg-[#0078D4] hover:bg-[#106EBE] active:bg-[#005A9E] text-white px-4 py-1.5 rounded-md font-medium transition-colors flex items-center gap-1.5"
            >
              <Download className="w-3.5 h-3.5" />
              Download
            </a>
          </nav>
        </div>
      </header>

      {/* ── HERO ── */}
      <section className="relative pt-36 pb-28 px-6 overflow-hidden">
        {/* subtle grid */}
        <div
          className="pointer-events-none absolute inset-0 opacity-[0.035]"
          style={{
            backgroundImage: `linear-gradient(#fff 1px, transparent 1px), linear-gradient(90deg, #fff 1px, transparent 1px)`,
            backgroundSize: "72px 72px",
          }}
        />
        {/* blue glow */}
        <div className="pointer-events-none absolute top-0 left-1/2 -translate-x-1/2 w-[600px] h-[300px] rounded-full bg-[#0078D4]/10 blur-[120px]" />

        <div className="relative max-w-4xl mx-auto">
          {/* pill badge */}
          <div className="inline-flex items-center gap-2 mb-8 border border-zinc-800 rounded-full px-3 py-1 bg-zinc-950">
            <span className="w-1.5 h-1.5 rounded-full bg-amber-400 animate-pulse" />
            <span className="text-xs font-mono text-zinc-400">Canary v0.1.1 · Windows 10 / 11</span>
          </div>

          <h1 className="text-5xl sm:text-6xl md:text-7xl font-bold tracking-tight leading-[1.04] mb-7">
            Debloat Windows.
            <br />
            <span className="text-zinc-500">Done right.</span>
          </h1>

          <p className="text-lg sm:text-xl text-zinc-400 max-w-2xl leading-relaxed mb-10">
            Manifest-driven, dry-run first, always reversible.{" "}
            <span className="text-zinc-300">Open-source Windows cleanup</span> with a native GUI,
            full JSON audit trail, and one-command rollback.
          </p>

          {/* CTAs */}
          <div className="flex flex-wrap items-center gap-3 mb-12">
            <a
              href={RAW_INSTALLER}
              download="Install.ps1"
              className="inline-flex items-center gap-2 bg-white text-black hover:bg-zinc-100 active:bg-zinc-200 px-5 py-2.5 rounded-lg text-sm font-semibold transition-colors"
            >
              <Download className="w-4 h-4" />
              Download installer
            </a>
            <Link
              href={GITHUB}
              className="inline-flex items-center gap-2 border border-zinc-800 text-zinc-300 hover:border-zinc-600 hover:text-white px-5 py-2.5 rounded-lg text-sm font-medium transition-colors"
            >
              <Github className="w-4 h-4" />
              View on GitHub
            </Link>
          </div>

          {/* terminal */}
          <div className="rounded-xl border border-zinc-800 bg-zinc-950 overflow-hidden shadow-2xl shadow-black/50">
            <div className="flex items-center gap-2 px-4 py-3 border-b border-zinc-800/80">
              <div className="flex gap-1.5">
                <span className="w-3 h-3 rounded-full bg-zinc-700" />
                <span className="w-3 h-3 rounded-full bg-zinc-700" />
                <span className="w-3 h-3 rounded-full bg-zinc-700" />
              </div>
              <span className="ml-1 text-xs text-zinc-500 font-mono">PowerShell — Administrator</span>
            </div>
            <div className="flex items-center gap-4 px-5 py-4">
              <div className="font-mono text-sm text-zinc-300 min-w-0 flex-1 overflow-hidden">
                <span className="text-zinc-600 select-none">PS C:\&gt; </span>
                <span className="break-all">{INSTALL_CMD}</span>
              </div>
              <CopyButton text={INSTALL_CMD} />
            </div>
          </div>

          <p className="mt-3 text-xs text-zinc-600">
            Run in an <strong className="text-zinc-500">elevated</strong> PowerShell window.
            Always run a dry-run preview before applying changes.
          </p>
        </div>
      </section>

      {/* ── PRINCIPLES ── */}
      <section className="py-20 px-6 border-t border-zinc-900">
        <div className="max-w-5xl mx-auto">
          <div className="grid grid-cols-1 md:grid-cols-3 divide-y md:divide-y-0 md:divide-x divide-zinc-900 border border-zinc-900 rounded-2xl overflow-hidden">
            {PRINCIPLES.map(({ icon: Icon, title, body }) => (
              <div key={title} className="bg-zinc-950/50 p-8 hover:bg-zinc-950 transition-colors">
                <div className="w-9 h-9 rounded-lg bg-[#0078D4]/10 border border-[#0078D4]/20 flex items-center justify-center mb-6">
                  <Icon className="w-4 h-4 text-[#0078D4]" />
                </div>
                <h3 className="font-semibold text-white mb-2.5 text-[15px]">{title}</h3>
                <p className="text-sm text-zinc-500 leading-relaxed">{body}</p>
              </div>
            ))}
          </div>
        </div>
      </section>

      {/* ── FEATURE AREAS ── */}
      <section className="py-20 px-6">
        <div className="max-w-5xl mx-auto">
          <p className="text-xs text-zinc-600 uppercase tracking-[0.15em] font-mono mb-4">
            Feature areas
          </p>
          <h2 className="text-3xl font-bold mb-3">What gets cleaned up</h2>
          <p className="text-zinc-500 mb-10 max-w-lg">
            Every area is labeled Stable, Beta, or Alpha — no surprises.
          </p>

          <div className="grid grid-cols-1 sm:grid-cols-2 gap-3">
            {FEATURE_AREAS.map(({ icon: Icon, label, note }) => (
              <div
                key={label}
                className="group flex items-start gap-4 border border-zinc-900 rounded-xl p-5 hover:border-zinc-700 hover:bg-zinc-950 transition-all duration-150"
              >
                <div className="w-8 h-8 rounded-lg bg-zinc-900 flex items-center justify-center shrink-0 mt-0.5 group-hover:bg-zinc-800 transition-colors">
                  <Icon className="w-4 h-4 text-zinc-400 group-hover:text-white transition-colors" />
                </div>
                <div>
                  <p className="text-sm font-semibold text-white mb-0.5">{label}</p>
                  <p className="text-xs text-zinc-600 group-hover:text-zinc-500 transition-colors">{note}</p>
                </div>
              </div>
            ))}
          </div>
        </div>
      </section>

      {/* ── MATURITY LABELS ── */}
      <section className="py-16 px-6 border-t border-zinc-900">
        <div className="max-w-5xl mx-auto">
          <div className="flex flex-col sm:flex-row items-start sm:items-center gap-6">
            <p className="text-xs text-zinc-600 uppercase tracking-[0.15em] font-mono shrink-0">
              Maturity
            </p>
            <div className="flex flex-wrap gap-3">
              {MATURITY.map(({ label, color, bg, dot }) => (
                <div
                  key={label}
                  className={`inline-flex items-center gap-2 border rounded-full px-3.5 py-1.5 ${bg}`}
                >
                  <span className={`w-1.5 h-1.5 rounded-full ${dot}`} />
                  <span className={`text-xs font-semibold ${color}`}>{label}</span>
                </div>
              ))}
              <div className="inline-flex items-center gap-2 border border-zinc-800 rounded-full px-3.5 py-1.5 bg-zinc-900/30">
                <span className="w-1.5 h-1.5 rounded-full bg-zinc-600" />
                <span className="text-xs font-semibold text-zinc-500">Unreleased</span>
              </div>
            </div>
            <p className="text-sm text-zinc-600 sm:ml-auto max-w-sm">
              Every GUI checkbox and CLI flag carries a maturity badge. Alpha features are opt-in and should be previewed on a VM first.
            </p>
          </div>
        </div>
      </section>

      {/* ── INSTALL OPTIONS ── */}
      <section className="py-20 px-6 border-t border-zinc-900">
        <div className="max-w-5xl mx-auto">
          <p className="text-xs text-zinc-600 uppercase tracking-[0.15em] font-mono mb-4">Install</p>
          <h2 className="text-3xl font-bold mb-3">Get started in minutes</h2>
          <p className="text-zinc-500 mb-12">Three ways in — all pointing at the same open-source scripts.</p>

          <div className="grid grid-cols-1 md:grid-cols-3 gap-4">
            {/* one-liner */}
            <div className="border border-zinc-800 rounded-2xl p-6 flex flex-col">
              <div className="flex items-center gap-2 mb-1">
                <Terminal className="w-4 h-4 text-[#0078D4]" />
                <span className="text-sm font-semibold">One-liner</span>
                <span className="ml-auto text-[10px] font-semibold bg-[#0078D4]/10 text-[#0078D4] border border-[#0078D4]/20 px-2 py-0.5 rounded-full">
                  Recommended
                </span>
              </div>
              <p className="text-xs text-zinc-600 mb-4 mt-2 leading-relaxed">
                Open an elevated PowerShell and paste this command. The installer checks prerequisites,
                downloads the latest release, verifies scripts, and offers to launch the GUI.
              </p>
              <div className="bg-black rounded-lg p-3 font-mono text-xs text-zinc-400 break-all mb-3 flex-1 flex items-start">
                <span className="text-zinc-700 mr-1 shrink-0">PS&gt;</span>
                {INSTALL_CMD}
              </div>
              <CopyButton text={INSTALL_CMD} variant="outline" label="Copy one-liner" className="w-full justify-center" />
            </div>

            {/* direct download */}
            <div className="border border-zinc-800 rounded-2xl p-6 flex flex-col">
              <div className="flex items-center gap-2 mb-1">
                <Download className="w-4 h-4 text-zinc-400" />
                <span className="text-sm font-semibold">Direct download</span>
              </div>
              <p className="text-xs text-zinc-600 mb-4 mt-2 leading-relaxed">
                Download the installer script directly, inspect it, then run from an elevated PowerShell.
                No blind execution.
              </p>
              <div className="mt-auto space-y-2">
                <a
                  href={RAW_INSTALLER}
                  download="Install.ps1"
                  className="flex items-center justify-center gap-2 text-sm text-zinc-300 border border-zinc-700 rounded-lg px-4 py-2.5 hover:border-zinc-500 hover:text-white transition-colors w-full"
                >
                  <Download className="w-3.5 h-3.5" />
                  Install.ps1
                </a>
                <a
                  href={`${GITHUB}/archive/refs/heads/main.zip`}
                  className="flex items-center justify-center gap-2 text-sm text-zinc-500 border border-zinc-800 rounded-lg px-4 py-2.5 hover:border-zinc-600 hover:text-zinc-300 transition-colors w-full"
                >
                  <Download className="w-3.5 h-3.5" />
                  ZIP archive
                </a>
              </div>
            </div>

            {/* clone */}
            <div className="border border-zinc-800 rounded-2xl p-6 flex flex-col">
              <div className="flex items-center gap-2 mb-1">
                <Github className="w-4 h-4 text-zinc-400" />
                <span className="text-sm font-semibold">Clone &amp; run</span>
              </div>
              <p className="text-xs text-zinc-600 mb-4 mt-2 leading-relaxed">
                Clone the repository and run the scripts directly. Best for contributors or anyone
                who wants to inspect everything first.
              </p>
              <div className="bg-black rounded-lg p-3 font-mono text-xs text-zinc-400 break-all mb-3 flex-1">
                <span className="text-zinc-700">$</span>{" "}
                git clone https://github.com/<br />
                {"    "}Mykola-08/windows-debloated-canary
              </div>
              <Link
                href={GITHUB}
                className="flex items-center justify-center gap-2 text-sm text-zinc-400 border border-zinc-800 rounded-lg px-4 py-2.5 hover:border-zinc-600 hover:text-white transition-colors w-full"
              >
                <Github className="w-3.5 h-3.5" />
                Open on GitHub
              </Link>
            </div>
          </div>
        </div>
      </section>

      {/* ── CLI REFERENCE ── */}
      <section className="py-20 px-6 border-t border-zinc-900">
        <div className="max-w-5xl mx-auto">
          <p className="text-xs text-zinc-600 uppercase tracking-[0.15em] font-mono mb-4">
            CLI reference
          </p>
          <h2 className="text-3xl font-bold mb-3">For power users</h2>
          <p className="text-zinc-500 mb-10">
            The GUI builds and shows you the exact command it will run. You can also drive everything
            from the terminal.
          </p>

          <div className="rounded-2xl border border-zinc-800 bg-zinc-950 overflow-hidden shadow-2xl shadow-black/30">
            <div className="flex items-center gap-2 px-5 py-3.5 border-b border-zinc-800">
              <div className="flex gap-1.5">
                <span className="w-3 h-3 rounded-full bg-zinc-700" />
                <span className="w-3 h-3 rounded-full bg-zinc-700" />
                <span className="w-3 h-3 rounded-full bg-zinc-700" />
              </div>
              <span className="ml-1 text-xs text-zinc-500 font-mono">Invoke-WinDeepDebloat.ps1</span>
            </div>
            <div className="p-6 space-y-6">
              {CLI_SNIPPETS.map(({ comment, cmd }) => (
                <div key={comment}>
                  <p className="font-mono text-xs text-zinc-600 mb-1.5">{comment}</p>
                  <div className="flex items-start gap-3 group">
                    <code className="font-mono text-sm text-zinc-200 flex-1 break-all leading-relaxed">{cmd}</code>
                    <CopyButton text={cmd} className="opacity-0 group-hover:opacity-100 mt-0.5" />
                  </div>
                </div>
              ))}
            </div>
          </div>
        </div>
      </section>

      {/* ── SAFETY ── */}
      <section className="py-20 px-6 border-t border-zinc-900">
        <div className="max-w-5xl mx-auto grid grid-cols-1 md:grid-cols-2 gap-6">
          {/* canary warning */}
          <div className="border border-amber-900/40 bg-amber-950/10 rounded-2xl p-7">
            <div className="flex items-center gap-3 mb-4">
              <div className="w-8 h-8 rounded-lg bg-amber-500/10 border border-amber-500/20 flex items-center justify-center">
                <Shield className="w-4 h-4 text-amber-400" />
              </div>
              <h3 className="font-semibold text-white">This is a canary build</h3>
            </div>
            <p className="text-sm text-zinc-400 leading-relaxed">
              Alpha and Beta features are experimental. Always run a{" "}
              <strong className="text-white">dry-run preview</strong> before applying. Create a
              System Restore point before any apply run. Test Alpha features on a{" "}
              <strong className="text-white">disposable VM</strong> first.
            </p>
          </div>

          {/* protected */}
          <div className="border border-zinc-800 rounded-2xl p-7">
            <div className="flex items-center gap-3 mb-4">
              <div className="w-8 h-8 rounded-lg bg-zinc-800 flex items-center justify-center">
                <Lock className="w-4 h-4 text-zinc-400" />
              </div>
              <h3 className="font-semibold text-white">Always protected</h3>
            </div>
            <p className="text-sm text-zinc-500 leading-relaxed">
              Defender · Firewall · Windows Update · WinGet ·
              BITS · Activation · Recovery · Drivers ·
              Networking · Audio · Input · Bluetooth · Biometrics · Printing
            </p>
            <p className="text-xs text-zinc-700 mt-3">
              These components are hardcoded off-limits — no manifest action can touch them.
            </p>
          </div>
        </div>
      </section>

      {/* ── FOOTER ── */}
      <footer className="border-t border-zinc-900 py-14 px-6">
        <div className="max-w-5xl mx-auto flex flex-col md:flex-row items-start md:items-center justify-between gap-8">
          <div>
            <div className="flex items-center gap-2.5 mb-2.5">
              <span className="w-5 h-5 rounded bg-[#0078D4] flex items-center justify-center text-[10px] font-bold text-white leading-none">
                W
              </span>
              <span className="text-sm font-semibold">Windows Debloated Canary</span>
            </div>
            <p className="text-xs text-zinc-600 leading-relaxed max-w-xs">
              MIT License · Built on{" "}
              <a
                href="https://github.com/Raphire/Win11Debloat"
                className="hover:text-zinc-400 transition-colors underline underline-offset-2"
              >
                Win11Debloat
              </a>{" "}
              by Raphire · Windows 10 / 11
            </p>
          </div>

          <nav className="flex flex-wrap gap-x-6 gap-y-2 text-sm text-zinc-600">
            {[
              { label: "GitHub",      href: GITHUB },
              { label: "Docs",        href: `${GITHUB}/blob/main/README.md` },
              { label: "Contributing",href: `${GITHUB}/blob/main/CONTRIBUTING.md` },
              { label: "Issues",      href: `${GITHUB}/issues` },
              { label: "Security",    href: `${GITHUB}/blob/main/SECURITY.md` },
              { label: "License",     href: `${GITHUB}/blob/main/LICENSE` },
            ].map(({ label, href }) => (
              <a key={label} href={href} className="hover:text-white transition-colors">
                {label}
              </a>
            ))}
          </nav>
        </div>
      </footer>

    </div>
  )
}
