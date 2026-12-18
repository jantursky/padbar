import { defineConfig } from "blume";

// Fonts come from the @fontsource packages, so the build downloads nothing.
const face = (family: string, weight: number) => ({
  src: `./node_modules/@fontsource/${family}/files/${family}-latin-${weight}-normal.woff2`,
  weight,
});

export default defineConfig({
  title: "Padbar",
  description:
    "An open-source macOS menu bar remote for Android TV and Google TV, with a Swift package and a command line client.",
  logo: { image: "/logo.svg", text: "Padbar" },
  github: { owner: "jantursky", repo: "padbar", branch: "main", dir: "apps/docs" },
  footer: {
    copyright: "MIT License. Not affiliated with or endorsed by Google or NVIDIA.",
  },
  theme: {
    accent: { light: "#0036ff", dark: "#2f5bff" },
    background: { light: "#ffffff", dark: "#05061b" },
    mode: "system",
    fonts: {
      display: { name: "Inter Tight", variants: [face("inter-tight", 500)] },
      body: {
        name: "Inter",
        variants: [face("inter", 400), face("inter", 500), face("inter", 600)],
      },
      mono: {
        name: "Geist Mono",
        fallback: "mono",
        variants: [face("geist-mono", 400), face("geist-mono", 500)],
      },
    },
  },
  ai: { openInChat: false },
  // No analytics, so a rating would go nowhere.
  feedback: false,
});
