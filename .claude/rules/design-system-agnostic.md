---
description: The design system is feature-agnostic; components and tokens carry no product or feature names
paths:
  - "packages/lume_design_system/**/*.dart"
---

# Design system stays feature-agnostic

`packages/lume_design_system` holds **visual building blocks**. It must not know which feature, game or screen uses them.

**Do**

- Name a component by what it **is**: `AmountBadge`, `StatChip`, `SpeechBubble`, `ChecklistRow`, `LumeProgressBar`.
- Take content and behaviour from the caller: text, icons, colors, avatars, `Widget` slots, callbacks. No copy, mascot or brand art baked in.
- Add a generic option to an existing component (for example `StatChip.cap`) instead of a feature-flavoured copy.
- Build the feature-specific piece **in the app** (`lib/layers/presentation/...`) by composing DS components with feature data and strings.
- Name Widgetbook use cases and test copy neutrally (`'Task'`, `'Welcome back!'`), not with feature vocabulary.

**Don't**

- Put a feature or domain word in a DS class, file, enum, parameter, doc comment or example: `RewardBadge`, `EnergyBar`, `MergeItemTile`, `RewardKind.coins`.
- Map domain concepts to visuals inside the DS (energy → bolt icon + primary, coins → coin icon + amber). That mapping belongs to the caller.
- Import `package:lume/` or `package:auror/` (already blocked) or encode a product rule such as a limit, a stage or an order.

**Quick test:** if the component only makes sense inside one feature, or its name would change if another feature used it, it belongs in the app, not in the DS. A *speech bubble* is generic (a speech is a speech); a *reward badge* is not (it names where it is used).

Mechanical CI: `tool/check_architecture.sh` covers imports only. This rule is checked in review (`lume-auror-architecture` skill).
