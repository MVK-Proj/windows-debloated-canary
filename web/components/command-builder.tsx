"use client"

import { useState, useMemo } from "react"
import Link from "next/link"
import { CopyButton } from "@/components/copy-button"
import { cn } from "@/lib/utils"
import {
  Terminal, ChevronDown, ChevronRight, Zap, Lock,
  Check, ShieldCheck, Trash2,
} from "lucide-react"

// ─── types ───────────────────────────────────────────────────────────────────

type Profile = "Balanced" | "Privacy" | "Gaming" | "MaxSpace"

const ALL_CATEGORIES = [
  "Privacy", "AI", "System", "WindowsUpdate", "Appearance",
  "StartSearch", "Taskbar", "FileExplorer", "Multitasking",
  "OptionalFeatures", "Browsers", "Cleanup", "Startup",
] as const
type Category = (typeof ALL_CATEGORIES)[number]

interface DevTool { name: string; id: string; category: string }

const DEV_TOOLS: DevTool[] = [
  { name: "Git",              id: "Git.Git",                    category: "Core"      },
  { name: "Node.js LTS",      id: "OpenJS.NodeJS.LTS",          category: "Core"      },
  { name: "Python 3.13",      id: "Python.Python.3.13",         category: "Core"      },
  { name: "GitHub CLI",       id: "GitHub.cli",                 category: "Core"      },
  { name: "VS Code",          id: "Microsoft.VisualStudioCode", category: "Editors"   },
  { name: "Cursor",           id: "Anysphere.Cursor",           category: "Editors"   },
  { name: "Windows Terminal", id: "Microsoft.WindowsTerminal",  category: "Terminal"  },
  { name: "PowerShell 7",     id: "Microsoft.PowerShell",       category: "Terminal"  },
  { name: "Oh My Posh",       id: "JanDeLaune.OhMyPosh",        category: "Terminal"  },
  { name: "Claude Desktop",   id: "Anthropic.Claude",           category: "AI"        },
  { name: "Docker Desktop",   id: "Docker.DockerDesktop",       category: "Infra"     },
  { name: "Azure CLI",        id: "Microsoft.AzureCLI",         category: "Infra"     },
  { name: "Postman",          id: "Postman.Postman",            category: "Tools"     },
  { name: "GitHub Desktop",   id: "GitHub.GitHubDesktop",       category: "Tools"     },
  { name: "Rust (rustup)",    id: "Rustlang.Rustup",            category: "Languages" },
  { name: "Go",               id: "GoLang.Go",                  category: "Languages" },
]
const DEV_CATEGORIES = ["Core", "Editors", "Terminal", "AI", "Infra", "Tools", "Languages"] as const

interface State {
  profile: Profile
  restorePoint: boolean
  dryRun: boolean
  force: boolean
  allCategories: boolean
  categories: Set<Category>
  // individual tweaks
  disableTelemetry: boolean
  disableCopilot: boolean
  disableEdgeAI: boolean
  disableEdgeBackground: boolean
  disableEdgePrompts: boolean
  disableNotepadAI: boolean
  disablePaintAI: boolean
  hideTaskview: boolean
  enableSandbox: boolean
  enableWSL: boolean
  removeWingetBloat: boolean
  disableHibernation: boolean
  // dev tools
  devApps: Set<string>
  devToolsEnabled: boolean
}

const DEFAULT_STATE: State = {
  profile: "Balanced",
  restorePoint: true,
  dryRun: true,
  force: false,
  allCategories: true,
  categories: new Set(ALL_CATEGORIES),
  disableTelemetry: false,
  disableCopilot: false,
  disableEdgeAI: false,
  disableEdgeBackground: false,
  disableEdgePrompts: false,
  disableNotepadAI: false,
  disablePaintAI: false,
  hideTaskview: false,
  enableSandbox: false,
  enableWSL: false,
  removeWingetBloat: false,
  disableHibernation: false,
  devApps: new Set(),
  devToolsEnabled: false,
}

// ─── command builder ─────────────────────────────────────────────────────────

function buildCommand(s: State): string {
  const parts: string[] = [".\\Invoke-WinDeepDebloat.ps1"]

  parts.push(`-Profile ${s.profile}`)
  parts.push("-RunDefaults")

  if (s.restorePoint) parts.push("-RestorePoint")
  if (s.dryRun) parts.push(`-DryRunReport "$env:TEMP\\wdc-preview.json"`)

  if (!s.allCategories && s.categories.size > 0) {
    parts.push(`-Categories ${[...s.categories].join(",")}`)
  }

  if (s.disableTelemetry) parts.push("-DisableTelemetry")
  if (s.disableCopilot)   parts.push("-DisableCopilot")
  if (s.disableEdgeAI)    parts.push("-DisableEdgeAI")
  if (s.disableEdgeBackground) parts.push("-DisableEdgeBackground")
  if (s.disableEdgePrompts)    parts.push("-DisableEdgePrompts")
  if (s.disableNotepadAI) parts.push("-DisableNotepadAI")
  if (s.disablePaintAI)   parts.push("-DisablePaintAI")
  if (s.hideTaskview)     parts.push("-HideTaskview")
  if (s.enableSandbox)    parts.push("-EnableSandbox")
  if (s.enableWSL)        parts.push("-EnableWSL")
  if (s.removeWingetBloat) parts.push("-RemoveWingetBloat")
  if (s.disableHibernation) parts.push("-DisableHibernation")

  if (s.force) parts.push("-Force")

  if (s.devToolsEnabled && s.devApps.size > 0) {
    parts.push(`-DevApps ${[...s.devApps].join(",")}`)
  }

  return parts.join(" ")
}

// ─── sub-components ──────────────────────────────────────────────────────────

function SectionLabel({ children }: { children: React.ReactNode }) {
  return (
    <p className="text-[10px] font-mono uppercase tracking-[0.15em] text-zinc-600 mb-3">
      {children}
    </p>
  )
}

function Toggle({
  checked,
  onChange,
  label,
  note,
  danger,
}: {
  checked: boolean
  onChange: (v: boolean) => void
  label: string
  note?: string
  danger?: boolean
}) {
  return (
    <button
      onClick={() => onChange(!checked)}
      className={cn(
        "flex items-start gap-3 w-full text-left p-3 rounded-xl border transition-all duration-150",
        checked
          ? danger
            ? "border-amber-500/30 bg-amber-500/5"
            : "border-[#0078D4]/30 bg-[#0078D4]/5"
          : "border-zinc-800 hover:border-zinc-700 bg-transparent",
      )}
    >
      <span
        className={cn(
          "w-4 h-4 rounded border flex items-center justify-center shrink-0 mt-0.5 transition-colors",
          checked
            ? danger
              ? "bg-amber-500 border-amber-500"
              : "bg-[#0078D4] border-[#0078D4]"
            : "border-zinc-600 bg-transparent",
        )}
      >
        {checked && <Check className="w-2.5 h-2.5 text-white" />}
      </span>
      <div className="flex-1 min-w-0">
        <p className={cn("text-sm font-medium leading-tight", checked ? "text-white" : "text-zinc-400")}>
          {label}
        </p>
        {note && <p className="text-xs text-zinc-600 mt-0.5 leading-relaxed">{note}</p>}
      </div>
    </button>
  )
}

// ─── main component ───────────────────────────────────────────────────────────

export function CommandBuilder() {
  const [state, setState] = useState<State>(DEFAULT_STATE)
  const [devOpen, setDevOpen] = useState(false)
  const [catOpen, setCatOpen] = useState(false)

  const command = useMemo(() => buildCommand(state), [state])

  const set = <K extends keyof State>(key: K, value: State[K]) =>
    setState(prev => ({ ...prev, [key]: value }))

  function toggleCategory(cat: Category) {
    setState(prev => {
      const next = new Set(prev.categories)
      if (next.has(cat)) next.delete(cat)
      else next.add(cat)
      return { ...prev, categories: next, allCategories: next.size === ALL_CATEGORIES.length }
    })
  }

  function toggleDevApp(id: string) {
    setState(prev => {
      const next = new Set(prev.devApps)
      if (next.has(id)) next.delete(id)
      else next.add(id)
      return { ...prev, devApps: next }
    })
  }

  function selectAllCategories(on: boolean) {
    setState(prev => ({
      ...prev,
      allCategories: on,
      categories: on ? new Set(ALL_CATEGORIES) : new Set(),
    }))
  }

  const PROFILE_CARDS: { id: Profile; label: string; desc: string; icon: React.ElementType }[] = [
    { id: "Balanced",  label: "Balanced",  desc: "Privacy + usability. Safe default.",          icon: ShieldCheck },
    { id: "Privacy",   label: "Privacy",   desc: "Aggressive privacy, minimal telemetry.",      icon: Lock        },
    { id: "Gaming",    label: "Gaming",    desc: "Performance focus, dark mode, mouse tuning.", icon: Zap         },
    { id: "MaxSpace",  label: "Max Space", desc: "Disk cleanup, disable unused features.",      icon: Trash2      },
  ]

  const TWEAKS = [
    { key: "disableTelemetry",     label: "Disable telemetry",            note: "Stop diagnostic data collection beyond policy minimum." },
    { key: "disableCopilot",       label: "Disable Copilot",              note: "Turn off Copilot in taskbar and system-wide." },
    { key: "disableEdgeAI",        label: "Disable Edge AI / Bing Chat",  note: "Remove Bing Chat sidebar and AI features in Edge." },
    { key: "disableEdgeBackground",label: "Disable Edge background mode", note: "Stop Edge running in the background when closed." },
    { key: "disableEdgePrompts",   label: "Disable Edge first-run prompts",note: "Skip import/setup wizards on first Edge launch." },
    { key: "disableNotepadAI",     label: "Disable Notepad AI",           note: "Turn off AI rewrite/suggest in Notepad." },
    { key: "disablePaintAI",       label: "Disable Paint AI",             note: "Remove AI image generation in Paint." },
    { key: "hideTaskview",         label: "Hide Task View button",        note: "Remove the Task View button from the taskbar." },
    { key: "enableSandbox",        label: "Enable Windows Sandbox",       note: "Install the Sandbox optional feature (reboot needed)." },
    { key: "enableWSL",            label: "Enable WSL",                   note: "Install WSL + VirtualMachinePlatform (reboot needed)." },
    { key: "removeWingetBloat",    label: "Remove WinGet bloat",          note: "Uninstall common bloatware via WinGet manifest." },
    { key: "disableHibernation",   label: "Disable hibernation",          note: "Reclaim hiberfil.sys disk space." },
  ] as const

  return (
    <div className="flex flex-col lg:flex-row gap-8 items-start">

      {/* ── LEFT: config panels ────────────────────────────────────────── */}
      <div className="flex-1 min-w-0 space-y-8">

        {/* PROFILE */}
        <div>
          <SectionLabel>01 — Profile preset</SectionLabel>
          <div className="grid grid-cols-2 sm:grid-cols-4 gap-3">
            {PROFILE_CARDS.map(({ id, label, desc, icon: Icon }) => (
              <button
                key={id}
                onClick={() => set("profile", id)}
                className={cn(
                  "flex flex-col items-start gap-3 p-4 rounded-xl border text-left transition-all duration-150",
                  state.profile === id
                    ? "border-[#0078D4]/60 bg-[#0078D4]/8 text-white"
                    : "border-zinc-800 hover:border-zinc-700 text-zinc-500 hover:text-zinc-300",
                )}
              >
                <Icon className={cn("w-5 h-5", state.profile === id ? "text-[#0078D4]" : "text-zinc-600")} />
                <div>
                  <p className="text-sm font-semibold leading-tight mb-1">{label}</p>
                  <p className="text-[11px] leading-relaxed text-zinc-600">{desc}</p>
                </div>
              </button>
            ))}
          </div>
        </div>

        {/* SAFETY */}
        <div>
          <SectionLabel>02 — Safety &amp; run mode</SectionLabel>
          <div className="grid grid-cols-1 sm:grid-cols-2 gap-2">
            <Toggle
              checked={state.restorePoint}
              onChange={v => set("restorePoint", v)}
              label="Create restore point"
              note="Snapshot system state before any change."
            />
            <Toggle
              checked={state.dryRun}
              onChange={v => set("dryRun", v)}
              label="Dry-run preview first"
              note="Write a JSON plan to %TEMP% — no changes applied."
            />
            <Toggle
              checked={state.force}
              onChange={v => set("force", v)}
              label="Bypass security confirmations"
              note="Skip the two-step CONFIRM prompt. Advanced / scripted use only."
              danger
            />
          </div>
        </div>

        {/* CATEGORIES */}
        <div>
          <button
            onClick={() => setCatOpen(v => !v)}
            className="flex items-center gap-2 text-left w-full group mb-3"
          >
            <p className="text-[10px] font-mono uppercase tracking-[0.15em] text-zinc-600 group-hover:text-zinc-400 transition-colors">
              03 — Feature categories
            </p>
            <span className="text-[10px] text-zinc-700 border border-zinc-800 rounded px-1.5 py-0.5">
              {state.allCategories ? "All" : `${state.categories.size} selected`}
            </span>
            {catOpen
              ? <ChevronDown className="w-3.5 h-3.5 text-zinc-600 ml-auto" />
              : <ChevronRight className="w-3.5 h-3.5 text-zinc-600 ml-auto" />
            }
          </button>

          {catOpen && (
            <div className="space-y-2">
              <button
                onClick={() => selectAllCategories(!state.allCategories)}
                className={cn(
                  "text-xs px-3 py-1.5 rounded-lg border transition-colors",
                  state.allCategories
                    ? "border-[#0078D4]/40 text-[#0078D4] bg-[#0078D4]/8"
                    : "border-zinc-700 text-zinc-400 hover:border-zinc-600",
                )}
              >
                {state.allCategories ? "✓ All categories" : "Select all"}
              </button>
              <div className="grid grid-cols-2 sm:grid-cols-3 gap-1.5">
                {ALL_CATEGORIES.map(cat => (
                  <button
                    key={cat}
                    onClick={() => toggleCategory(cat)}
                    className={cn(
                      "flex items-center gap-2 px-3 py-2 rounded-lg border text-xs text-left transition-all",
                      state.categories.has(cat)
                        ? "border-zinc-700 bg-zinc-900 text-white"
                        : "border-zinc-900 text-zinc-600 hover:border-zinc-800 hover:text-zinc-500",
                    )}
                  >
                    <span
                      className={cn(
                        "w-2 h-2 rounded-sm shrink-0",
                        state.categories.has(cat) ? "bg-[#0078D4]" : "bg-zinc-800",
                      )}
                    />
                    {cat}
                  </button>
                ))}
              </div>
            </div>
          )}

          {!catOpen && (
            <p className="text-xs text-zinc-700">
              Click to expand and pick specific categories. Default runs all.
            </p>
          )}
        </div>

        {/* TWEAKS */}
        <div>
          <SectionLabel>04 — Individual tweaks</SectionLabel>
          <div className="grid grid-cols-1 sm:grid-cols-2 gap-2">
            {TWEAKS.map(({ key, label, note }) => (
              <Toggle
                key={key}
                checked={state[key] as boolean}
                onChange={v => set(key, v)}
                label={label}
                note={note}
              />
            ))}
          </div>
        </div>

        {/* DEV TOOLS */}
        <div>
          <button
            onClick={() => setDevOpen(v => !v)}
            className="flex items-center gap-2 text-left w-full group mb-3"
          >
            <p className="text-[10px] font-mono uppercase tracking-[0.15em] text-zinc-600 group-hover:text-zinc-400 transition-colors">
              05 — Developer tools
            </p>
            <span className="text-[10px] text-zinc-700 border border-zinc-800 rounded px-1.5 py-0.5">
              {state.devApps.size > 0 ? `${state.devApps.size} selected` : "none"}
            </span>
            {devOpen
              ? <ChevronDown className="w-3.5 h-3.5 text-zinc-600 ml-auto" />
              : <ChevronRight className="w-3.5 h-3.5 text-zinc-600 ml-auto" />
            }
          </button>

          {devOpen && (
            <div className="rounded-xl border border-zinc-800 bg-zinc-950 overflow-hidden">
              <div className="flex items-center justify-between px-4 py-3 border-b border-zinc-800">
                <div className="flex items-center gap-2">
                  <Toggle
                    checked={state.devToolsEnabled}
                    onChange={v => set("devToolsEnabled", v)}
                    label="Install selected tools via WinGet"
                  />
                </div>
              </div>
              <div className={cn("p-4 space-y-4", !state.devToolsEnabled && "opacity-40 pointer-events-none")}>
                {DEV_CATEGORIES.map(cat => {
                  const tools = DEV_TOOLS.filter(t => t.category === cat)
                  return (
                    <div key={cat}>
                      <p className="text-[10px] font-mono uppercase tracking-[0.12em] text-zinc-600 mb-2">{cat}</p>
                      <div className="grid grid-cols-1 sm:grid-cols-2 gap-1.5">
                        {tools.map(({ name, id }) => (
                          <button
                            key={id}
                            onClick={() => toggleDevApp(id)}
                            className={cn(
                              "flex items-center gap-2.5 text-[11px] px-3 py-2 rounded-lg border transition-all text-left",
                              state.devApps.has(id)
                                ? "border-[#0078D4]/40 bg-[#0078D4]/8 text-white"
                                : "border-zinc-800 text-zinc-500 hover:border-zinc-700 hover:text-zinc-400",
                            )}
                          >
                            <span
                              className={cn(
                                "w-3.5 h-3.5 rounded border flex items-center justify-center shrink-0",
                                state.devApps.has(id)
                                  ? "bg-[#0078D4] border-[#0078D4]"
                                  : "border-zinc-700 bg-transparent",
                              )}
                            >
                              {state.devApps.has(id) && <Check className="w-2.5 h-2.5 text-white" />}
                            </span>
                            <span className="font-medium">{name}</span>
                            <span className="ml-auto font-mono text-[9px] text-zinc-700 truncate max-w-[90px]">{id}</span>
                          </button>
                        ))}
                      </div>
                    </div>
                  )
                })}
              </div>
            </div>
          )}

          {!devOpen && (
            <p className="text-xs text-zinc-700">
              Click to expand and select packages to install via WinGet.
            </p>
          )}
        </div>
      </div>

      {/* ── RIGHT: sticky command output ───────────────────────────────── */}
      <div className="w-full lg:w-[340px] xl:w-[400px] shrink-0">
        <div className="sticky top-20 space-y-3">
          <div className="rounded-2xl border border-zinc-800 bg-zinc-950 overflow-hidden shadow-2xl shadow-black/60">

            {/* header */}
            <div className="flex items-center gap-2 px-5 py-3 border-b border-zinc-800 bg-zinc-900/60">
              <Terminal className="w-4 h-4 text-[#0078D4]" />
              <span className="text-sm font-semibold flex-1">Your command</span>
              <span className="text-[10px] font-mono text-zinc-600">Invoke-WinDeepDebloat.ps1</span>
            </div>

            {/* prompt + command */}
            <div className="px-5 py-5">
              <p className="font-mono text-[10px] text-zinc-600 mb-1.5 select-none">PS C:\WDC&gt;</p>
              <p className="font-mono text-[12px] text-zinc-200 leading-relaxed break-all whitespace-pre-wrap">
                {command}
              </p>
            </div>

            {/* copy */}
            <div className="px-5 pb-5">
              <CopyButton
                text={command}
                variant="outline"
                label="Copy command"
                className="w-full justify-center"
              />
            </div>

            {/* parameter summary */}
            <div className="border-t border-zinc-800/60 px-5 py-4 space-y-1.5">
              <p className="text-[10px] font-mono uppercase tracking-[0.12em] text-zinc-600 mb-2">Parameters applied</p>
              {[
                { on: true,              label: `Profile: ${state.profile}` },
                { on: state.restorePoint, label: "-RestorePoint" },
                { on: state.dryRun,       label: "-DryRunReport" },
                { on: state.force,        label: "-Force", danger: true },
                { on: !state.allCategories, label: `-Categories (${state.categories.size})` },
                { on: state.disableTelemetry,     label: "-DisableTelemetry" },
                { on: state.disableCopilot,       label: "-DisableCopilot" },
                { on: state.disableEdgeAI,        label: "-DisableEdgeAI" },
                { on: state.disableEdgeBackground,label: "-DisableEdgeBackground" },
                { on: state.disableEdgePrompts,   label: "-DisableEdgePrompts" },
                { on: state.disableNotepadAI,     label: "-DisableNotepadAI" },
                { on: state.disablePaintAI,       label: "-DisablePaintAI" },
                { on: state.hideTaskview,         label: "-HideTaskview" },
                { on: state.enableSandbox,        label: "-EnableSandbox" },
                { on: state.enableWSL,            label: "-EnableWSL" },
                { on: state.removeWingetBloat,    label: "-RemoveWingetBloat" },
                { on: state.disableHibernation,   label: "-DisableHibernation" },
                { on: state.devToolsEnabled && state.devApps.size > 0, label: `-DevApps (${state.devApps.size})` },
              ]
                .filter(p => p.on)
                .map(({ label, danger }) => (
                  <div key={label} className="flex items-center gap-2">
                    <span className={cn("w-1 h-1 rounded-full shrink-0", danger ? "bg-amber-500" : "bg-[#0078D4]")} />
                    <span className={cn("font-mono text-[11px]", danger ? "text-amber-400" : "text-zinc-400")}>{label}</span>
                  </div>
                ))
              }
            </div>
          </div>

          {/* install note */}
          <div className="rounded-xl border border-zinc-900 bg-zinc-950/60 px-4 py-3">
            <p className="text-[11px] text-zinc-600 leading-relaxed">
              Run this command after cloning or using the{" "}
              <Link href="/#install" className="text-zinc-500 hover:text-white underline underline-offset-2 transition-colors">
                one-liner installer
              </Link>.
              Requires an elevated PowerShell session.
            </p>
          </div>
        </div>
      </div>
    </div>
  )
}
