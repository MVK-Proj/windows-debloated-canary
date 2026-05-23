import type { Metadata } from "next"
import { GeistSans } from "geist/font/sans"
import { GeistMono } from "geist/font/mono"
import "./globals.css"

export const metadata: Metadata = {
  title: "Windows Debloated Canary — Debloat Windows. Done right.",
  description:
    "Manifest-driven, dry-run first, always reversible. Open-source Windows 10/11 cleanup with a native WPF GUI, JSON audit trail, and full rollback support.",
  openGraph: {
    title: "Windows Debloated Canary",
    description:
      "Manifest-driven, dry-run first, always reversible. Open-source Windows 10/11 cleanup.",
    type: "website",
    siteName: "Windows Debloated Canary",
  },
  twitter: {
    card: "summary_large_image",
    title: "Windows Debloated Canary",
    description: "Manifest-driven, dry-run first, always reversible Windows cleanup.",
  },
}

export default function RootLayout({ children }: { children: React.ReactNode }) {
  return (
    <html lang="en" className={`${GeistSans.variable} ${GeistMono.variable}`}>
      <body className="font-sans antialiased bg-black text-white">{children}</body>
    </html>
  )
}
