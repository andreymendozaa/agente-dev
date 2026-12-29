# Prompts para Stitch y Google AI Studio

Se completan con datos reales del proyecto. Nunca se entregan con huecos.

## Diseño inicial
```text
Design a [web app] for [users] whose main job is to [outcome].

PRODUCT: purpose, primary action, constraints.
SCREENS, in order: [screen: goal and content].
HIERARCHY: focal point, navigation model, secondary content.
COMPONENTS AND STATES: default, hover, focus, active, disabled, loading, empty, error, success, validation.
VISUAL DIRECTION: design idea grounded in the product; typography scale; color roles; spacing and density; surfaces, borders, radii; iconography; motion.
RESPONSIVE: how navigation, tables and actions change on tablet and mobile, not only how columns stack.
ACCESSIBILITY: readable contrast, visible focus, labels, keyboard use, touch targets.
SOURCE MATERIAL: what to preserve; what must not be copied.
AVOID: [generic patterns that do not fit].
Use realistic content lengths. Do not invent metrics, testimonials or brands.
```

## Rediseño
Igual que el anterior, y además:
```text
Treat the attached interface as the object to transform, not as a mood board.
PRESERVE: [...]
CHANGE: [...]
Do not remove preserved content or flows.
```

## Corrección puntual
```text
Refine the current design. Do not redesign it.
KEEP UNCHANGED: [...]
FIX: 1. [problem, location, expected result]
Check the correction at the affected breakpoints.
Do not introduce a new visual language or touch unrelated screens.
```

## Entrega a Google AI Studio
```text
Build a frontend that faithfully implements the approved design attached. Do not reinterpret it.
SOURCE OF TRUTH: approved screens, DESIGN.md, copy, assets, responsive rules, states.
SCREENS AND ROUTES: [...]
API CONTRACT: use these types and operations: [...]. Isolate the data layer in one module so mock data can be replaced.
STRUCTURE: reusable components, centralized design tokens, no unnecessary dependencies.
STATES: loading, empty, error, success, disabled, validation, focus.
DO NOT ADD: database, authentication services, deployment, analytics or secrets in client code.
ACCEPTANCE: matches the approved design; all routes present; states work; responsive hierarchy preserved; builds without errors.
Compare the live preview with the approved design before finishing.
```

## Corrección de implementación
```text
Refine the existing implementation. Do not regenerate it.
The approved design is authoritative.
KEEP UNCHANGED: [...]
MISMATCHES: 1. [route/component, current, expected]
Verify affected breakpoints and states, and confirm there are no regressions.
```
