# MediMe Design Tokens — Extracted from ui-proposal-4-screens.html

Source: `ui-proposal-4-screens.html` — 31-screen "Senior First" proposal  
Phone canvas: **390 × 844 px** · Font: **Inter** (Google Fonts)

---

## 1. Color Tokens

### CSS `:root` Variables

| CSS Variable | Value | Usage |
|---|---|---|
| `--grad` | `linear-gradient(135deg, #00C9A7 0%, #1A7FFF 100%)` | Header backgrounds, primary buttons, FAB, gradient cards |
| `--teal` | `#00C9A7` | Brand teal, gradient start |
| `--blue` | `#1A7FFF` | Brand blue, gradient end |
| `--primary` | `#0d9488` | Active nav items, links, field borders (focused), timeline dots, chip active bg |
| `--bg` | `#f0f4f8` | App scaffold background, OTP input bg |
| `--surface` | `#ffffff` | Card backgrounds, form sheet background, bottom nav |
| `--surface2` | `#f8fafb` | Secondary surface (reschedule button bg) |
| `--text` | `#111827` | Primary body text |
| `--text2` | `#374151` | Secondary body text, field labels |
| `--text3` | `#6b7280` | Tertiary text, placeholders, timestamps, captions |
| `--border` | `#e2e8f0` | Dividers, card borders, unselected input borders |
| `--danger` | `#ef4444` | Error states, cancel buttons, log-out, allergy chips |
| `--warn` | `#f59e0b` | Warning banners, refill alerts, countdown timers |
| `--success` | `#10b981` | Confirmed status, "Normal" lab result badge, password strength |
| `--accent` | `#2dd4bf` | Accent teal (dark-theme primary) |

### Semantic / One-off Colors (used inline, not as variables)

| Color | Hex | Context |
|---|---|---|
| Wordmark accent | `#a5f3fc` | `<em>Me</em>` in "MediMe" logotype on gradient bg |
| Confirmed badge bg | `#d1fae5` | Appointment status "Confirmed" |
| Confirmed badge text | `#065f46` | Appointment status "Confirmed" |
| Pending badge bg | `#fef3c7` | Appointment status "Pending", "Refill Soon" |
| Pending badge text | `#92400e` | Appointment status "Pending" |
| Warning card bg | `#fffbeb` | Medication reminder card, OTP attempt warning |
| Warning card border | `#fcd34d` | Medication reminder card |
| Warning text dark | `#b45309` | Warning body text |
| New result banner bg | `#eff6ff` | Lab result notification, pharmacy ETA summary |
| New result banner border | `#93c5fd` | Lab result notification |
| New result text | `#1e40af` | Lab result banner heading |
| New result sub | `#3b82f6` | Lab result banner subtext |
| Success card bg | `#f0fdf4` | DoctorBot hint, booking confirmed hint, medications selected |
| Success card border | `#86efac` | DoctorBot hint card |
| Success card text | `#166534` | DoctorBot hint text |
| Success card alt border | `#bbf7d0` | Forgot password success, refill selection |
| Success card alt text | `#047857` | Forgot password success text |
| Success deep text | `#065f46` | "Check Your Email" heading |
| Success icon bg | `#10b981` | Check icon circle |
| Teal bg light | `#f0fdfa` | OTP active box bg, selected bio-sex/blood-type chip bg |
| Teal bg light border | `#99f6e4` | Encrypted field badge border, clinical info banner border |
| Encrypted badge text | `#0d9488` | Clinical info text (same as `--primary`) |
| Danger card bg | `#fef2f2` | Log-out card, cancel appointment button, allergy chip bg |
| Danger card border | `#fca5a5` | Log-out card border, cancel button border |
| Pending amber (badge) | `#fef3c7` / `#92400e` | Medication "Refill Soon" badge |
| Toggle off bg | `#e5e7eb` | Toggle switch off state |
| Blue icon bg | `#eff6ff` | Calendar icon container, appointment items |
| Blue icon stroke | `#3b82f6` | Calendar icon stroke |
| Amber icon bg | `#fef3c7` | Schedule star icon bg |
| Amber icon stroke | `#f59e0b` | Schedule star icon stroke |
| Medication item bg | `#f0fdf4` | Medication row bg in report detail |
| Medication badge bg | `#f1f5f9` | Dosage frequency chip bg |
| Open now bg | `#f0f9ff` | Pharmacy "Open now" chip |
| Open now text | `#0369a1` | Pharmacy "Open now" chip |
| Closes info bg | `#fef9c3` | Pharmacy "Closes X PM" chip |
| Closes info text | `#a16207` | Pharmacy "Closes X PM" chip |
| Pharmacy ETA text | `#1d4ed8` | Summary "2 medications selected" |
| Family avatar gradients | `#60a5fa→#3b82f6`, `#f472b6→#ec4899`, `#34d399→#10b981` | Avatar initials circles |

---

## 2. Typography

### Font Family
```
font-family: 'Inter', sans-serif
```
Loaded via Google Fonts: `wght@400;500;600;700;800`

### Font Sizes & Weights Used

| Element | Size | Weight | Color |
|---|---|---|---|
| App title "MediMe" (splash) | `42px` | `800` | `#fff` |
| Splash tagline | `17px` | `500` | `rgba(255,255,255,.75)` |
| Page title (grad-hdr) | `24px` | `800` | `#fff` |
| Registration page title | `26px` | `800` | `#fff` |
| Login/confirm "Welcome back" | `26px` | `800` | `#fff` |
| Home greeting name | `22px` | `800` | `#fff` |
| Profile name | `22px` | `800` | `#fff` |
| Booking confirmed title | `26px` | `800` | `#fff` |
| Registration complete "Welcome" | `30px` | `800` | `#fff` |
| Header screen title (newer screens) | `24px` | `800` | `#fff` |
| Wordmark | `20px` | `800` | `#fff` |
| Wordmark (small, in-page) | `15px` | `800` | `#fff` |
| Logo/app small header | `19–22px` | `800` | `#fff` |
| Section title | `16px` | `700` | `var(--text)` |
| Card primary text (doctor name, etc.) | `17px` | `700` | `var(--text)` |
| Card primary text (smaller) | `16px` | `700–800` | `var(--text)` |
| Card primary text (15px tier) | `15px` | `700–800` | `var(--text)` |
| Card body / sub-info | `14px` | `400–600` | `var(--text2)` |
| Card caption / meta | `13px` | `400–600` | `var(--text3)` |
| Badge / status label | `12px` | `700` | varies |
| Timestamp / age | `12px` | `400` | `var(--text3)` |
| Field label | `15px` | `600` | `var(--text2)` |
| Field placeholder | `16px` | `400` | `var(--text3)` |
| Field placeholder (notes) | `14px` | `400` | `var(--text3)` |
| Primary button | `18px` | `700` | `#fff` |
| Outline button | `16px` | `600` | `var(--primary)` |
| Danger button | `18px` | `700` | `#fff` |
| Chip label | `13px` | `600` | `var(--text2)` / `#fff` active |
| Bottom nav label | `10px` | `600` | `var(--text3)` / `var(--primary)` active |
| Notification title | `15px` | `700` | `var(--text)` |
| Notification body | `13px` | `400` | `var(--text2)` |
| Timeline date label | `11px` | `600` | `var(--text3)`, `letter-spacing: .05em` |
| Timeline event title | `16px` | `700` | `var(--text)` |
| Timeline event body | `13px` | `400` | `var(--text2)` |
| Section sub-headers (ALL CAPS) | `13px` | `700` | `var(--text3)`, `letter-spacing: .05–.06em` |
| OTP digit | `28px` | `800` | `var(--text)` / `var(--primary)` |
| Booking ID | `14px` | `700` | `var(--primary)`, `font-variant-numeric: tabular-nums` |
| Page subtitle | `14px` | `400` | `rgba(255,255,255,.8)` |
| "or" divider | `13px` | `500` | `var(--text3)` |
| DoctorBot sub | `12px` | `400` | `rgba(255,255,255,.8)` |

### Text Utilities
- `letter-spacing: -.02em` — page H1 header
- `letter-spacing: -.03em` — wordmark
- `letter-spacing: -.04em` — splash title
- `letter-spacing: .05–.06em` — ALL CAPS section sub-headers
- `font-variant-numeric: tabular-nums` — Booking ID, countdown timers
- `line-height: 1.5` — chat bubbles, body copy
- `line-height: 1.6` — report body text, legal copy

---

## 3. Spacing & Layout

### Phone Shell
| Property | Value |
|---|---|
| Width | `390px` |
| Height | `844px` |
| Border radius | `48px` |
| Display scale | `0.64` (transform) |
| Box shadow | `0 0 0 10px #0f172a, 0 24px 60px rgba(0,0,0,.5)` |

### Status Bar
| Property | Value |
|---|---|
| Padding | `14px 22px 0` |
| Time font size | `15px`, weight `700` |
| Icon font size | `12px`, weight `600` |

### Gradient Header (`.grad-hdr`)
| Property | Value |
|---|---|
| Padding | `52px 20px 20px` |
| Padding tall variant | `52px 20px 32px` |

### Compact Gradient Header (newer screens)
| Property | Value |
|---|---|
| Height | `130px` |
| Padding | `0 22px` |
| Title padding-bottom | `18px` |

### Form Sheet (rounded card overlapping header)
| Property | Value |
|---|---|
| Border radius | `24px 24px 0 0` |
| Margin top (overlap) | `-16px` to `-20px` |
| Padding top | `24px–28px` |

### Bottom Navigation Bar (`.bnav`)
| Property | Value |
|---|---|
| Height | `80px` |
| Padding bottom | `12px` |
| Background | `var(--surface)` |
| Border top | `1px solid var(--border)` |
| Icon size | `22 × 22px` |
| Label size | `10px` |
| Gap (icon to label) | `3px` |
| Min item width | `56px` |
| Justify | `space-around` |

### Cards (`.card`)
| Property | Value |
|---|---|
| Background | `var(--surface)` |
| Border radius | `16px` |
| Padding | `16px` |
| Margin | `0 16px 12px` |
| Box shadow | `0 1px 4px rgba(0,0,0,.06)` |

### Card Variants
| Variant | Additional style |
|---|---|
| `.card.grad-card` | `background: var(--grad); color: #fff` |
| `.card.warn-card` | `background: #fffbeb; border: 1.5px solid #fcd34d` |
| `.card.danger-card` | `background: #fef2f2; border: 2px solid var(--danger)` |
| Info card (newer screens) | `background: #fff; border-radius: 16px; padding: 16–18px; box-shadow: 0 2px 10px rgba(0,0,0,.06)` |
| Info card (smaller) | `box-shadow: 0 2px 8px rgba(0,0,0,.06)` |

### Input Fields (`.field-wrap`, `.field-box`)
| Property | Value |
|---|---|
| Outer margin | `0 20px 14px` |
| Label size/weight | `15px / 600` |
| Label margin-bottom | `6px` |
| Box background | `var(--surface)` |
| Box border | `1.5px solid var(--border)` |
| Box border radius | `12px` |
| Box height (single line) | `56px` |
| Box padding | `0 16px` |
| Placeholder size | `16px` |
| Textarea height | `64px` |
| Textarea padding | `12px 16px` |

### Input Fields (newer pattern, 2px border)
| Property | Value |
|---|---|
| Border | `2px solid var(--border)` |
| Border radius | `14px` |
| Padding | `16px 18px` |
| Font size | `17px` |

### Buttons
| Variant | Height | Padding | Border Radius | Font Size | Weight |
|---|---|---|---|---|---|
| `.btn-grad` (primary) | `56px` | `0 20px` | `14px` | `18px` | `700` |
| `.btn-outline` | `52px` | `0 20px` | `14px` | `16px` | `600` |
| `.btn-danger` | `60px` | `0 16px` | `14px` | `18px` | `700` |
| Grad button (newer screens) | auto | `18px` horizontal | `14px` | `18px` | `800` |
| Inline "Book" button | auto | `8px 14px` | `10px` | `14px` | `700` |
| Inline "Take/Refill" button | auto | `6px 12px` | `8px` | `13px` | `700` |
| Appointment action button | auto | `8px` | `8px` | `13px` | `700` |
| DoctorBot CTA (inside card) | auto | `10px 14px` | `10px` | `15px` | `600` |
| FAB | `58–60px` circle | — | `50%` | — | — |

### Chips (`.chip`)
| Property | Value |
|---|---|
| Background | `var(--surface)` |
| Border | `1.5px solid var(--border)` |
| Border radius | `20px` |
| Padding | `8px 14px` |
| Font size | `13px` |
| Weight | `600` |
| Active bg | `var(--primary)` |
| Active border | `var(--primary)` |
| Active color | `#fff` |

### Selection Chips (blood type, conditions, bio-sex)
| Property | Value |
|---|---|
| Border (unselected) | `1.5px solid var(--border)` |
| Border (selected) | `2px solid var(--primary)` |
| Background (selected) | `#f0fdfa` |
| Border radius | `10–12px` |
| Padding | `8px 12px` |
| Font size | `13–14px` |
| Weight (selected) | `700` |
| Weight (unselected) | `600` |

### Date Picker Pills
| Property | Value |
|---|---|
| Width | `52px` |
| Padding | `10px 0` |
| Border radius | `12px` |
| Day label size | `11px`, weight `600` |
| Day number size | `20px`, weight `800` |
| Selected: gradient bg, white text | `var(--grad)` |
| Unselected: white bg, border | `1.5px solid var(--border)` |

### Time Slot Grid
| Property | Value |
|---|---|
| Grid columns | `1fr 1fr 1fr` |
| Gap | `8px` |
| Slot padding | `12px` |
| Border radius | `10px` |
| Font size | `15px`, weight `700` (selected) / `600` (unselected) |
| Disabled opacity | `0.5` |

### Appointment Tabs
| Property | Value |
|---|---|
| Tab padding | `14px` |
| Font size | `15px` |
| Active weight | `700`, color `var(--primary)` |
| Active border-bottom | `2px solid var(--primary)` |
| Inactive weight | `600`, color `var(--text3)` |
| Border bottom of tab bar | `1px solid var(--border)` |

### Appointment Card (colored left border variant)
| Property | Value |
|---|---|
| Border-left confirmed | `4px solid var(--primary)` |
| Border-left pending | `4px solid #f59e0b` |

### Status Badges
| Property | Value |
|---|---|
| Border radius | `6px` |
| Padding | `3px 8px` |
| Font size | `12px`, weight `700` |

### Timeline
| Property | Value |
|---|---|
| Dot size | `12 × 12px`, `border-radius: 50%` |
| Dot color (default) | `var(--primary)` |
| Dot color (warn) | `#f59e0b` |
| Dot color (blue) | `var(--blue)` |
| Dot color (success) | `#10b981` |
| Line width | `2px` |
| Line color | `var(--border)` |
| Item gap | `12px` (horizontal, between dot column and content) |
| Item padding-bottom | `20px` |

### Notification Row
| Property | Value |
|---|---|
| Padding | `14px 16px` |
| Border-bottom | `1px solid var(--border)` |
| Gap | `12px` |
| Unread indicator size | `10 × 10px`, `border-radius: 5px`, `background: var(--primary)` |
| Icon size | `22px` |

### Progress Bar (Registration)
| Property | Value |
|---|---|
| Overall bar bg | `rgba(255,255,255,.25)` |
| Overall bar height | `6px`, `border-radius: 4px` |
| Fill color | `#fff` |
| Step indicator height | `3px`, `border-radius: 2px` |
| Step active | `#fff` |
| Step done | `rgba(255,255,255,.5)` |
| Step pending | `rgba(255,255,255,.35)` |

### OTP Boxes
| Property | Value |
|---|---|
| Box size | `52 × 64px` |
| Border radius | `12–14px` |
| Border (filled) | `2px solid var(--primary)` |
| Border (active) | `2.5px solid var(--primary)` |
| Border (empty) | `2px solid var(--border)` |
| Digit size | `28px`, weight `800` |
| Background (filled) | `var(--bg)` or `#fff` |
| Background (active) | `#f0fdfa` |

### Password Strength Indicator
| Property | Value |
|---|---|
| Bar height | `3px` (registration) / `6px` (reset) |
| Border radius | `2–3px` |
| Gap between bars | `4–6px` |
| Strong: | `var(--success)` all bars |
| Medium: | mixed `#10b981`, `#f59e0b`, `var(--border)` |

### Toggle Switch
| Property | Value |
|---|---|
| Track size | `52 × 30px` |
| Border radius | `15px` |
| ON background | `var(--grad)` |
| OFF background | `#e5e7eb` |
| Knob size | `24 × 24px`, `border-radius: 50%`, `background: #fff` |
| Knob shadow | `0 2px 4px rgba(0,0,0,.2)` |
| ON knob position | `margin-left: auto` (right side) |

### Chat Bubbles (DoctorBot)
| Property | Value |
|---|---|
| Bot bubble bg | `var(--surface)`, `border: 1px solid var(--border)` |
| Bot bubble border-radius | `16px 16px 16px 4px` |
| Bot bubble padding | `12px 14px` |
| Bot bubble max-width | `260px` |
| User bubble bg | `var(--grad)` |
| User bubble border-radius | `16px 16px 4px 16px` |
| User bubble padding | `12px 14px` |
| User bubble max-width | `240px` |
| Bot avatar size | `32 × 32px`, `border-radius: 16px` |
| Font size | `14px`, `line-height: 1.5` |

### Chat Input Bar
| Property | Value |
|---|---|
| Background | `var(--surface)` |
| Border-top | `1px solid var(--border)` |
| Padding | `12px 16px 24px` |
| Input pill background | `var(--bg)` |
| Input pill height | `48px`, `border-radius: 24px`, `padding: 0 16px` |
| Send button size | `48 × 48px`, `border-radius: 24px`, `background: var(--grad)` |

### Quick Action Grid (Home)
| Property | Value |
|---|---|
| Grid | `1fr 1fr` |
| Gap | `10px` |
| Margin | `0 16px 12px` |
| Cell padding | `18px 10px` |
| Icon size | `28px` emoji |
| Label size | `14px`, weight `700` |

### Scroll Area
| Property | Value |
|---|---|
| Overflow | `overflow-y: auto` |
| Scrollbar | hidden (`display: none` via webkit) |
| Height | `calc(100% - 80px)` with bnav, varies per screen |

### Profile Avatar (large)
| Property | Value |
|---|---|
| Size | `80 × 80px`, `border-radius: 40px` |
| Background | `rgba(255,255,255,.2)` |
| Font size | `40px` emoji |
| Margin | `0 auto 12px` |

### Profile List Row
| Property | Value |
|---|---|
| Padding | `14px 16px` |
| Border-bottom | `1px solid var(--border)` |
| Gap | `12px` |
| Icon size | `20px` emoji |
| Row font size | `15px`, weight `600` |
| Chevron | `›` or SVG `path d="M9 18l6-6-6-6"` at `18px` |

### Section Title (`.section-title`)
| Property | Value |
|---|---|
| Font size | `16px` |
| Weight | `700` |
| Color | `var(--text)` |
| Padding | `12px 16px 8px` |

### General Spacing Reference
| Token | Value | Usage |
|---|---|---|
| Page horizontal margin | `16px` | Cards, buttons |
| Form horizontal margin | `20px` | Fields, "Forgot" link |
| Section padding (newer screens) | `18–20px` | Content area padding |
| Inter-card gap | `10–12px` | Between cards |
| Inter-item gap (lists) | `8–10px` | Between list items |
| Header text gap | `4px` / `6px` | Title to subtitle spacing |
| Logo row gap | `8px` | Logo icon to wordmark |

---

## 4. Component Specs

### Header / Gradient Header
- Background: `var(--grad)` (teal→blue 135deg)
- Padding: `52px 20px 20px` (standard), `52px 20px 32px` (tall)
- Compact variant (screens 20+): fixed height `130–160px`, column layout, title pushed to bottom
- Back button: white circle `36–40px`, `background: rgba(255,255,255,.2)`, back-arrow SVG
- Wordmark: EKG SVG logo + "MediMe" text, em color `#a5f3fc`

### Card
```
background: var(--surface)
border-radius: 16px
padding: 16px
margin: 0 16px 12px
box-shadow: 0 1px 4px rgba(0,0,0,.06)
```
Newer card pattern: `border-radius: 16px`, `padding: 16–18px`, `box-shadow: 0 2px 8–10px rgba(0,0,0,.06)`

### Primary Button (`.btn-grad`)
```
background: var(--grad)
color: #fff
border-radius: 14px
height: 56px
font-size: 18px
font-weight: 700
margin: 0 20px
display: flex, align-items: center, justify-content: center
```

### Outline Button (`.btn-outline`)
```
border: 2px solid var(--primary)
color: var(--primary)
border-radius: 14px
height: 52px
font-size: 16px
font-weight: 600
margin: 0 20px
```

### Danger Button (`.btn-danger`)
```
background: var(--danger)
color: #fff
border-radius: 14px
height: 60px
font-size: 18px
font-weight: 700
margin: 0 16px
```

### Chip / Specialty Pill (`.chip`)
```
background: var(--surface)
border: 1.5px solid var(--border)
border-radius: 20px
padding: 8px 14px
font-size: 13px
font-weight: 600
color: var(--text2)
```
Active: `background: var(--primary); border-color: var(--primary); color: #fff`

### Bottom Navigation Bar (`.bnav`)
- 4 tabs: Home, Book, History, Profile
- Icons: 22px SVG, `stroke: var(--text3)`, `fill: none`, `stroke-width: 2`, `stroke-linecap: round`, `stroke-linejoin: round`
- Active: `stroke: var(--primary)`, label `color: var(--primary)`
- Tab min-width: `56px`

### Timeline Item
```
Layout: flex row, gap: 12px
Left column: dot (12×12 circle) + vertical line (2px wide, var(--border))
Right column: date label (11px/600/var(--text3)), title (16px/700), body (13px)
padding-bottom: 20px per item
```
Dot colors by event type:
- `appointment` / default: `var(--primary)` (`#0d9488`)
- `prescription` / warn: `#f59e0b`
- `followup`: `var(--blue)` (`#1A7FFF`)
- `lab_result` / success: `#10b981`

### Doctor Card (booking list)
```
display: flex, gap: 12px, align-items: flex-start
Avatar: 56×56px circle, gradient bg, 24px emoji
Name: 17px/700/var(--text)
Specialty + exp: 13px/var(--text3)
Rating + next slot: 13px/var(--text2)
Book button: inline, padding 8px 14px, border-radius 10px, var(--grad)
```

### Appointment Card (my appointments)
```
border-left: 4px solid [primary|warn color]
Status badge: 6px border-radius, 3px 8px padding, 12px/700
Doctor name: 17px/700
Specialty: 14px/var(--text3)
Date row: 14px/600/var(--text2)
Action buttons (3-col): border-radius 8px, padding 8px, 13px/700
- Join Now: var(--grad)/white
- Reschedule: var(--surface2), 1px border var(--border)
- Cancel: #fef2f2 bg, 1px border #fca5a5, color var(--danger)
```

### Medication Card
```
Name: 17px/700 with emoji prefix
Badge (status): 6px radius, 3px 8px, 12px/700
Dosage: 14px/var(--text2)
Prescriber: 13px/var(--text3)
Remaining/refills: 13px/var(--text3), danger color for low days
```

### Notification Row
```
Layout: flex, gap 12px
Unread dot: 10×10px circle, var(--primary)
Icon: 22px emoji
Title: 15px/700/var(--text)
Body: 13px/var(--text2)
Timestamp: 12px/var(--text3)
Border-bottom: 1px solid var(--border)
```

### DoctorBot Chat Header
```
Background: var(--grad), padding 52px 20px 20px
Avatar: 44×44px circle, rgba(255,255,255,.2), 22px emoji
Name: 20px/800/#fff
Subtitle: 13px/rgba(255,255,255,.75)
Disclaimer bar: #fffbeb, border-bottom 1px #fcd34d, 12px, color #92400e
```

### Profile Page Header
```
Background: var(--grad), padding 52px 20px 40px, text-align: center
Avatar circle: 80×80px, rgba(255,255,255,.2), 40px emoji
Name: 22px/800/#fff
Role + ID: 14px/rgba(255,255,255,.8)
```

### FAB (Floating Action Button)
```
Size: 58–60px circle
Background: var(--grad)
border-radius: 50%
box-shadow: 0 6px 20px rgba(13,148,136,.45)
Position: absolute, bottom: 28px, right: 22px
Icon: 28px SVG, stroke/fill #fff
```

### Consent Checkbox
```
Checkbox box: 24×24px, border-radius: 6px
Checked: background var(--primary), border var(--primary)
Check SVG: 13×10, white stroke
Label: 14px/var(--text2), line-height 1.5
```

### Encrypted Field Badge
```
Background: #f0fdfa
Border: 1px solid #99f6e4
Border-radius: 4px
Padding: 1px 6px
Font: 10px/700/var(--primary)
Text: "ENCRYPTED"
```

---

## 5. Screen-by-Screen Breakdown

### Screen 01 — Splash
- **Background:** `var(--grad)` full screen
- **Layout:** centered column, `justify-content: center`
- **EKG logo:** SVG 120×96px, white stroke
- **Title:** "MediMe" 42px/800, "Me" colored `#a5f3fc`
- **Tagline:** "Your Health, Simplified" 17px/500/rgba(255,255,255,.75), margin-top 10px
- **Progress indicator:** 48×4px white rounded bar, margin-top 80px, `rgba(255,255,255,.4)`

### Screen 02 — Login
- **Header:** gradient, padding `52px 20px 36px`; logo row + "Welcome back" 26px/800 + "Sign in" 15px
- **Form sheet:** `border-radius: 24px 24px 0 0`, overlap `-20px`, padding `28px 0 0`
- **Fields:** Email, Password (standard field-wrap/field-box)
- **Forgot link:** right-aligned, 14px/600/var(--primary), padding `0 20px 16px`
- **Primary CTA:** `.btn-grad` "Sign In"
- **Divider:** flex row, 1px hr lines + "or" 13px/500/var(--text3)
- **Register prompt:** centered "Don't have an account?" 15px + "Create Account →" 17px/700/var(--primary)

### Screen 03 — Home
- **Header:** gradient, padding `52px 20px 22px`; greeting row (logo+name left, avatar right)
  - Greeting: 14px/rgba(255,255,255,.8) + name 22px/800/#fff
  - Avatar: 48px circle, `rgba(255,255,255,.25)`, emoji
- **Scroll area:** `calc(100% - 80px)`
- **Medication reminder:** `.card.warn-card`, margin-top 12px
- **DoctorBot card:** `.card.grad-card`, padding 18px
- **Quick grid:** 2×2, `1fr 1fr`, gap 10px
- **Next appointment:** `.card.grad-card`
- **Emergency SOS:** `.btn-danger`
- **Bottom nav:** Home active

### Screen 04 — Book Appointment
- **Header:** `.grad-hdr` + "Book Appointment" + "Choose a specialty"
- **Specialty chips:** flex row wrap, gap 8px, padding `14px 16px`, bg `var(--surface)`
- **Scroll area:** `calc(100% - 230px)`
- **Section title:** "Available Doctors"
- **Doctor cards:** 3 cards, avatar 56px, ratings, Book button
- **Bottom nav:** Book active

### Screen 05 — Select Time Slot
- **Header:** `.grad-hdr` + "Select Time Slot"
- **Doctor summary card:** flex row, avatar 48px, name/specialty
- **Date picker:** horizontal scroll, 52px pills, gap 8px
- **Time grid:** 3-col, 6 slots (1 disabled at opacity 0.5)
- **Notes field:** 64px textarea
- **Confirm button:** positioned `bottom: 24px` absolute

### Screen 06 — Booking Confirmed
- **Header:** gradient, centered, large ✓ in 72px circle, "Booking Confirmed!" 26px/800
- **Details card:** `border-radius: 20px`, `padding: 20px`, `box-shadow: 0 4px 16px rgba(0,0,0,.08)`
  - Section header: 13px/700/var(--text3), letter-spacing .06em
  - Rows: justify-content space-between, padding 10px 0, border-bottom
  - Booking ID: `font-variant-numeric: tabular-nums`, color `var(--primary)`
- **DoctorBot hint card:** `#f0fdf4`, border `#86efac`
- **Buttons:** `.btn-grad` "View My Appointments" + `.btn-outline` "Go to Home" (margin-top 10px)

### Screen 07 — My Appointments
- **Header:** `.grad-hdr` "My Appointments"
- **Tabs:** "Upcoming" (active, `--primary`) / "Past", border-bottom underline
- **Appointment cards:** colored left border (confirmed=primary, pending=warn)
- **Bottom nav:** Book active

### Screen 08 — Medical History
- **Header:** `.grad-hdr.tall` "Medical History" + "Your complete health timeline"
- **Scroll area:** `calc(100% - 180px)`, inner padding `16px`
- **Timeline:** 5 items, varying dot colors
- **"View Report →" chip:** `border: 1px solid var(--border)`, `border-radius: 8px`, `padding: 8px 10px`, 12px/600/var(--primary)
- **Bottom nav:** History active

### Screen 09 — Lab Results
- **Header:** `.grad-hdr`
- **New result banner:** `#eff6ff`, border `#93c5fd`, notification bell icon
- **Scroll area:** `calc(100% - 260px)`
- **Result cards:** status badge (Normal=green/Review=amber), "View Full Report →" 13px/600/var(--primary)
- **DoctorBot hint** at bottom
- **Bottom nav:** History active

### Screen 10 — My Medications
- **Header:** `.grad-hdr`
- **Warning banner:** `.card.warn-card` with refill alert
- **Scroll area:** `calc(100% - 260px)`
- **Medication cards:** name 17px + status badge, dosage 14px, prescriber 13px, days remaining (danger=5 days)
- **Bottom nav:** History active

### Screen 11 — DoctorBot Chat
- **Header:** gradient, flex row, 44px avatar + name/subtitle
- **Disclaimer bar:** amber, full-width
- **Chat scroll:** flex column, gap 12px
- **Input bar:** absolutely positioned bottom-0
- **Bottom nav:** none shown

### Screen 12 — Profile
- **Header:** gradient, centered, large avatar
- **Scroll area:** `calc(100% - 260px)`
- **List sections:** Account / Health / App
- **Zero-padding card style:** `padding: 0`, rows inside with `14px 16px` padding
- **Log Out row:** `#fef2f2 bg`, danger border, 16px/700/var(--danger)
- **Bottom nav:** Profile active

### Screen 13 — Notifications
- **Header:** `.grad-hdr`
- **Scroll area:** `calc(100% - 160px)`
- **Sections:** "New" and "Earlier"
- **Row style:** full-width, no card, `border-bottom: 1px solid var(--border)`
- **Unread dot:** 10px circle, primary color

### Screen 14 — Registration Step 1 (Account)
- **Header:** gradient + "Create Account" + "Free · Takes 3 minutes" + 4-step progress bar
- **Form sheet:** `border-radius: 24px 24px 0 0`, overlap `-16px`
- **Fields:** First Name, Last Name, Email, Password (with show/hide icon)
- **Password strength:** 4-bar indicator
- **CTA:** "Continue — Verify Email →"
- **Legal copy:** 13px, links in primary color

### Screen 15 — Email Verification (OTP)
- **Header:** gradient + step indicator
- **Form sheet:** `border-radius: 24px 24px 0 0`, overlap `-16px`, `padding: 28px 20px`
- **Instruction text:** 15px/var(--text2), line-height 1.6
- **OTP boxes:** 6 boxes, 52×64px, gap 10px, filled/active/empty states
- **Submit CTA:** opacity 0.5 until complete
- **Timer:** "Resend in 0:47" — tabular-nums
- **Attempt warning:** amber card

### Screen 16 — Registration Step 2 (Identity)
- **Fields:** DOB, Biological Sex selector (3-option), Phone, National ID/Passport
- **Bio-sex selector:** 3 equal columns, `border-radius: 12px`, selected = primary border + `#f0fdfa` bg
- **Encrypted badge** on National ID field

### Screen 17 — Registration Step 3 (Address & Emergency)
- **Sub-sections:** "YOUR ADDRESS" + "🚨 EMERGENCY CONTACT" with 1px divider
- **Address grid:** 2-col for City/State, `gap: 10px`, `padding: 0 20px 14px`
- **Section sub-header style:** 13px/700/var(--text3), letter-spacing .05em, all-caps

### Screen 18 — Registration Step 4 (Clinical Profile)
- **Encrypted info banner:** `#f0fdfa`, border `#99f6e4`, lock emoji
- **Blood type selector:** 8-option flex-wrap pills
- **Chronic conditions / Allergies:** flex-wrap pills with "+ Add" option
- **Allergy selected style:** `border: 2px solid var(--danger)`, `background: #fef2f2`, danger text
- **Consent checkboxes:** custom styled 24px boxes with SVG checkmark
- **CTAs:** "Complete Registration →" + "Skip for now →" (15px/600/var(--text3))

### Screen 19 — Registration Complete
- **Full gradient background**
- **Checkmark circle:** 100px, `rgba(255,255,255,.2)`, `border: 3px solid rgba(255,255,255,.5)`, 48px emoji
- **"Welcome, Sarah!"** 30px/800/#fff
- **Summary chips:** 3 items, `rgba(255,255,255,.15)` bg, `border-radius: 12px`, `padding: 12px 16px`
- **CTA:** white bg, `border-radius: 14px`, primary text, `padding: 16px 32px`, full width

### Screen 20 — Forgot Password
- **Header:** compact gradient 180px, back button row
- **Content:** `padding: 28px 22px`, flex column, gap 20px
- **Info card:** `border-radius: 16px`, `box-shadow: 0 2px 12px rgba(0,0,0,.06)`
- **Email field:** 2px border, `border-radius: 14px`, mail SVG icon prefix
- **CTA:** gradient, `border-radius: 14px`, `padding: 18px`
- **Success state:** `#f0fdf4`, border `#bbf7d0`, 16px checkmark circle (#10b981)

### Screen 21 — Reset Password
- **Header:** compact gradient 180px
- **New/Confirm fields:** 2px border, confirm field with green (#10b981) border when matching
- **Strength bars:** 6px height, 4 bars
- **CTA:** gradient button

### Screen 22 — MFA Verification
- **Header:** gradient, centered shield icon 72px, title + subtitle
- **Content:** `padding: 32px 22px`, gap 28px
- **6 OTP boxes:** 52×64px, `border: 2.5px solid var(--primary)` when filled
- **Info card:** white, `box-shadow: 0 2px 12px rgba(0,0,0,.06)`, countdown in warn color
- **CTA:** gradient button

### Screen 23 — Family Member Detail
- **Header:** gradient 190px, back button, avatar circle at bottom edge (`position: absolute, bottom: -40px`)
- **Content:** `padding: 50px 20px 20px` (accommodates avatar overflow)
- **Stats grid:** 2-col, `border-radius: 14px`, centered value `22px/800/var(--primary)`, label `12px/600/var(--text3)`
- **Appointment row:** flex, calendar icon in `#eff6ff` box `44×44px, border-radius: 12px`
- **Medication row:** combined card with frequency badge (`#f1f5f9` bg, `border-radius: 6px`)

### Screen 24 — Medication Refill
- **Header:** compact gradient 130px
- **Content:** `padding: 20px 18px`, gap 14px
- **Selection list:** selected items `#f0fdf4, border #bbf7d0`, unselected `var(--border)`
- **Pharmacy selector:** `border: 2px solid var(--primary)`, `border-radius: 14px`
- **Summary bar:** `#eff6ff`, `border-radius: 14px`, blue text
- **CTA:** gradient, `border-radius: 14px`, `padding: 17px`

### Screen 25 — Family Care
- **Header:** compact gradient 130px, title flush to bottom
- **FAB:** add-family button, gradient, 60px, bottom-right
- **Sections:** PENDING INVITATIONS / MY PROFILE / FAMILY MEMBERS
- **Self card:** gradient bg with white text
- **Family member rows:** white card, avatar initials circle (gradient), chevron

### Screen 26 — Pharmacy Orders
- **Header:** compact gradient 130px
- **Search bar:** `background: #fff; border: 2px solid var(--border); border-radius: 14px`, search icon
- **Pharmacy cards:** `border-radius: 16px`, info badges (open/closed status)

### Screen 27 — Reports List
- **Header:** compact gradient 130px
- **Report rows:** white `border-radius: 16px` cards, title 15px/800, doctor 13px, date 12px, chevron

### Screen 28 — Report Detail
- **Header:** gradient 160px, report title + doctor
- **Content sections:** SYMPTOMS / DIAGNOSIS / TREATMENT PLAN / MEDICATIONS
- **Section label:** 12px/700/var(--primary), letter-spacing .05em
- **Body text:** 14px/var(--text2), line-height 1.6
- **Medication rows:** `#f0fdf4` bg, `border-radius: 10px`, `padding: 10px 14px`

### Screen 29 — Schedule
- **Header:** compact gradient 130px
- **Week picker:** horizontal scroll, 52px pills with day/date
- **Schedule items:** white card `border-radius: 14px`, icon box `44×44px, border-radius: 12px`
- **Checkbox:** 28px rounded, unchecked = border only, checked = `#10b981` fill
- **FAB:** "+" button, gradient circle

### Screen 30 — Settings
- **Header:** compact gradient 130px
- **Content sections:** NOTIFICATIONS / ACCOUNT / APP
- **Toggle switches:** 52×30px track
- **Row dividers:** `1px solid var(--border)`, `padding: 10–12px 0`
- **Chevrons:** 18px SVG `#9ca3af`

### Screen 31 — Security Settings / MFA
- **Header:** gradient 160px
- **MFA toggle card:** icon box `44×44px #eff6ff, border-radius: 12px` with shield icon in `#3b82f6`

---

## 6. Flutter Implementation Notes

### Color Mappings (CSS → Flutter)
| CSS Token | Flutter | Hex |
|---|---|---|
| `--grad` start | `Color(0xFF00C9A7)` | `#00C9A7` |
| `--grad` end | `Color(0xFF1A7FFF)` | `#1A7FFF` |
| `--primary` | `Color(0xFF0D9488)` | `#0d9488` |
| `--bg` | `Color(0xFFF0F4F8)` | `#f0f4f8` |
| `--surface` | `Colors.white` | `#ffffff` |
| `--surface2` | `Color(0xFFF8FAFB)` | `#f8fafb` |
| `--text` | `Color(0xFF111827)` | `#111827` |
| `--text2` | `Color(0xFF374151)` | `#374151` |
| `--text3` | `Color(0xFF6B7280)` | `#6b7280` |
| `--border` | `Color(0xFFE2E8F0)` | `#e2e8f0` |
| `--danger` | `Color(0xFFEF4444)` | `#ef4444` |
| `--warn` | `Color(0xFFF59E0B)` | `#f59e0b` |
| `--success` | `Color(0xFF10B981)` | `#10b981` |
| `--accent` | `Color(0xFF2DD4BF)` | `#2dd4bf` |
| Wordmark "Me" | `Color(0xFFA5F3FC)` | `#a5f3fc` |
| Teal bg | `Color(0xFFF0FDFA)` | `#f0fdfa` |

### Gradient (Flutter `LinearGradient`)
```dart
LinearGradient(
  begin: Alignment.topLeft,  // approx 135deg
  end: Alignment.bottomRight,
  colors: [Color(0xFF00C9A7), Color(0xFF1A7FFF)],
)
```

### Key Radius Values
| Use | Flutter `BorderRadius` |
|---|---|
| Phone shell | `BorderRadius.circular(48)` |
| Card | `BorderRadius.circular(16)` |
| Form sheet | `BorderRadius.only(topLeft: 24, topRight: 24)` |
| Button (primary) | `BorderRadius.circular(14)` |
| Field box | `BorderRadius.circular(12)` |
| Chip | `BorderRadius.circular(20)` |
| Status badge | `BorderRadius.circular(6)` |
| OTP box | `BorderRadius.circular(12–14)` |
| Timeline dot | `BorderRadius.circular(6)` (12px circle) |
| Avatar (large profile) | `BorderRadius.circular(40)` |
| Avatar (home greeting) | `BorderRadius.circular(24)` |
| Doctor card avatar | `BorderRadius.circular(28)` |
| Icon box | `BorderRadius.circular(12)` |
| FAB | `BorderRadius.circular(30)` |

### Key Shadow Values
| Use | Flutter `BoxShadow` |
|---|---|
| Standard card | `BoxShadow(color: Color(0x0F000000), blurRadius: 4, offset: Offset(0,1))` |
| Elevated card | `BoxShadow(color: Color(0x14000000), blurRadius: 10, offset: Offset(0,2))` |
| Booking confirmed card | `BoxShadow(color: Color(0x14000000), blurRadius: 16, offset: Offset(0,4))` |
| FAB | `BoxShadow(color: Color(0x720D9488), blurRadius: 20, offset: Offset(0,6))` |
