# AttestCloud — Brand Guide

**AttestCloud** is the identity for the AWS + Terraform SOC 2 compliance project: infrastructure as code that proves its own compliance.

**Tagline:** *Compliant by default. Provable on demand.*

---

## Logo

| File | Use |
|---|---|
| [`logo.svg`](logo.svg) | Primary logo (mark + wordmark) on light backgrounds |
| [`logo-dark.svg`](logo-dark.svg) | Primary logo on navy or dark backgrounds |
| [`logo-mark.svg`](logo-mark.svg) | Mark only: favicon, GitHub avatar, social profile, diagrams |

![AttestCloud logo](logo.svg)

**The mark:** a **shield** (security and governance) holding a **cloud** (AWS) with a **check mark** (a passing control or attestation).

**Usage rules**
- Keep clear space around the logo equal to the height of the shield's check mark.
- Minimum size: mark 24 px; full logo 120 px wide.
- Don't recolor, stretch, rotate, outline or add shadows.
- The wordmark is always "Attest" in Navy and "Cloud" in Teal. On dark backgrounds use White and Teal Light.

---

## Colors

### Core

| Swatch | Name | Hex | RGB | Use |
|---|---|---|---|---|
| ![#0F2A44](https://placehold.co/24x24/0F2A44/0F2A44.png) | **Navy** (primary) | `#0F2A44` | 15, 42, 68 | Logo shield, headings, dark backgrounds |
| ![#0FA3A3](https://placehold.co/24x24/0FA3A3/0FA3A3.png) | **Teal** (accent) | `#0FA3A3` | 15, 163, 163 | Logo cloud, highlights, buttons, charts |
| ![#0B7A7A](https://placehold.co/24x24/0B7A7A/0B7A7A.png) | **Teal Dark** | `#0B7A7A` | 11, 122, 122 | Teal **text** and links on white (passes AA) |
| ![#2CC4C4](https://placehold.co/24x24/2CC4C4/2CC4C4.png) | **Teal Light** | `#2CC4C4` | 44, 196, 196 | Teal on dark backgrounds |

### Status (compliance states)

| Swatch | Name | Hex | Meaning |
|---|---|---|---|
| ![#1F9D55](https://placehold.co/24x24/1F9D55/1F9D55.png) | **Pass** | `#1F9D55` | Control passing / compliant |
| ![#E0A100](https://placehold.co/24x24/E0A100/E0A100.png) | **Warn** | `#E0A100` | Needs attention / drift detected |
| ![#C93C3C](https://placehold.co/24x24/C93C3C/C93C3C.png) | **Fail** | `#C93C3C` | Control failing / non-compliant |

### Neutrals

| Swatch | Name | Hex | Use |
|---|---|---|---|
| ![#FFFFFF](https://placehold.co/24x24/FFFFFF/FFFFFF.png) | White | `#FFFFFF` | Page background |
| ![#F4F7FA](https://placehold.co/24x24/F4F7FA/F4F7FA.png) | Cloud Gray | `#F4F7FA` | Section backgrounds, table stripes |
| ![#D5DDE5](https://placehold.co/24x24/D5DDE5/D5DDE5.png) | Border | `#D5DDE5` | Dividers, borders |
| ![#5B6B7C](https://placehold.co/24x24/5B6B7C/5B6B7C.png) | Slate | `#5B6B7C` | Secondary text |
| ![#1A1F24](https://placehold.co/24x24/1A1F24/1A1F24.png) | Ink | `#1A1F24` | Body text |

**Accessibility:** Navy and Ink on white exceed WCAG AAA. Plain Teal `#0FA3A3` is about 3:1 on white, so use it only for graphics, large text or buttons with white bold text. Use **Teal Dark** for body-size teal text.

**Proportion:** about 60% white or neutrals, 30% Navy, 10% Teal. Use status colors only for compliance states.

---

## Typography

| Role | Font | Weight |
|---|---|---|
| Headings / wordmark | **Inter** | 700 |
| Body | **Inter** | 400 / 500 |
| Code, Terraform, CLI output | **JetBrains Mono** | 400 |

Fallbacks: `'Segoe UI', Helvetica, Arial, sans-serif` and `Consolas, monospace`. Both fonts are free on Google Fonts.

---

## Design tokens

```css
:root {
  --ac-navy: #0F2A44;
  --ac-teal: #0FA3A3;
  --ac-teal-dark: #0B7A7A;
  --ac-teal-light: #2CC4C4;
  --ac-pass: #1F9D55;
  --ac-warn: #E0A100;
  --ac-fail: #C93C3C;
  --ac-white: #FFFFFF;
  --ac-cloud-gray: #F4F7FA;
  --ac-border: #D5DDE5;
  --ac-slate: #5B6B7C;
  --ac-ink: #1A1F24;
  --ac-font-sans: Inter, 'Segoe UI', Helvetica, Arial, sans-serif;
  --ac-font-mono: 'JetBrains Mono', Consolas, monospace;
}
```

---

## Voice

- **Evidence over claims:** "CloudTrail is enabled in all regions (CC7.2)", not "we're secure."
- **Plain and precise:** name the control, the resource and the result.
- **Calm:** findings are tasks to fix, not alarms.

## Where the brand shows up

- README header (`logo.svg`) and the GitHub repo and social avatar (`logo-mark.svg`)
- Architecture diagrams: Navy for AWS boundaries, Teal for data flow, status colors for control states
- The control matrix and the Vanta/Prowler demo slides
