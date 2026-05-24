import type { Metadata, Viewport } from "next"
import { GeistSans } from "geist/font/sans"
import { GeistMono } from "geist/font/mono"
import "./globals.css"

const SITE_URL = "https://windows-debloated-canary.vercel.app"
const SITE_NAME = "Windows Debloated Canary"
const DESCRIPTION =
  "Open-source Windows 10/11 cleanup. Manifest-driven, dry-run first, always reversible. Native GUI, full JSON audit trail, one-command rollback."

export const metadata: Metadata = {
  metadataBase: new URL(SITE_URL),
  title: {
    default: `${SITE_NAME} — Debloat Windows. The right way.`,
    template: `%s — ${SITE_NAME}`,
  },
  description: DESCRIPTION,
  keywords: [
    "windows debloat",
    "windows 11 debloat",
    "windows 10 cleanup",
    "powershell debloat",
    "remove bloatware windows",
    "windows privacy",
    "disable telemetry windows",
    "windows optimization",
    "win11debloat",
  ],
  authors: [{ name: "Mykola", url: "https://github.com/Mykola-08" }],
  creator: "Mykola-08",
  openGraph: {
    type: "website",
    url: SITE_URL,
    siteName: SITE_NAME,
    title: `${SITE_NAME} — Debloat Windows. The right way.`,
    description: DESCRIPTION,
  },
  twitter: {
    card: "summary_large_image",
    title: `${SITE_NAME} — Debloat Windows. The right way.`,
    description: DESCRIPTION,
  },
  robots: {
    index: true,
    follow: true,
    googleBot: { index: true, follow: true },
  },
  alternates: {
    canonical: SITE_URL,
  },
}

export const viewport: Viewport = {
  themeColor: "#000000",
  colorScheme: "dark",
  width: "device-width",
  initialScale: 1,
}

export default function RootLayout({ children }: { children: React.ReactNode }) {
  return (
    <html lang="en" className={`${GeistSans.variable} ${GeistMono.variable}`}>
      <body className="font-sans antialiased bg-black text-white">{children}</body>
    </html>
  )
}
