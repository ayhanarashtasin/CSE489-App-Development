---
name: hiring-material-design
description: Designs and reviews HiringManagementSystem's Flutter Material 3 UI. Use for themes, navigation shells, HR dashboards, candidate forms, exam screens, responsive layouts, and Android accessibility testing.
---

# Hiring Material 3 design

1. Read `screens.md` and identify the relevant screen IDs and UI states. Use its tokens, spacing and typography as the baseline. Use `ui-ux-pro-max` for design exploration and `flutter-build-responsive-layout` for Flutter constraints. Adapt generic visual suggestions to the Android Material 3 design; record any proposed departure in the existing specs.
2. Use `ThemeData`, `ColorScheme` and shared semantic tokens for light and dark themes. Keep HR lists dense but readable and give the candidate one clear next step. Use text and icons alongside status colors. Make errors, retry actions and irreversible decisions clear in context.
3. For timed exams, keep progress, remaining time, answer state and the primary action readable. Distinguish saved answers from unconfirmed drafts and reconnect states. Avoid distracting motion, respect reduced motion, and preserve the selected answer and scroll access on rotation or larger text.
4. Verify 360 dp, enlarged text, landscape and both themes. Use Flutter semantics and widget accessibility guidelines to check labels, contrast and 48 dp targets. Check reading order and focus with TalkBack on physical Android when available. Record the environments actually tested in `workflow.md`.
5. In Supabase-connected screens, distinguish expired sign-in from unavailable network access and route users to safe recovery. Preserve manual CV review if Groq evidence is missing or stale. Never show demo role switching or raw provider errors in connected mode.
