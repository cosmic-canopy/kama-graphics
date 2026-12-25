# Gaps found in kama, from building @kama/graphics

What this package hits in kama. Each entry is reduced to the smallest program that shows it and **run** on the version
it names. Never edit `../kama` from here: this file is how kama hears about it, relayed by the owner.

**Current compiler:** kama 0.9.964 (`52032a3b`, kyoten's pin since 2026-11-15), on which the gate is green. GFX-1's
part 1 was built on 0.9.949, part 2 on 0.9.956, part 3 on 0.9.960 to 0.9.964; the package was seeded on 0.9.831
(2026-11-03). What this package hit so far was filed in kyoten's `docs/KAMA_GAPS.md`, where the driving project keeps
them:
- KY-58: nothing reaches the `Shared` holding `this`. Open, kama's KR-395, reproduced unchanged on 0.9.1136; until it
  lands, `getObjectByName` searches a node's children and not the node itself (SPEC § The scene graph);
- KY-59: an operator released a node passed to it by value twice. Fixed in 0.9.960;
- KY-60: a chained operator's left operand was never freed. Fixed in 0.9.962;
- KY-61: across packages, an operator's result was untyped unless its type was imported. Fixed in 0.9.964;
- KY-62: a generic's type argument inferred from an operator expression was its left operand's type. Fixed in 0.9.964;
- KY-85: a `string` assigned through a `ref`-returning method was copied bit for bit, so a named local was dropped
  under it and the string it replaced never dropped. Fixed in 0.9.1157 (kama's `861748ed`), where such a store must say
  `give` or `copy`; the glTF loader's `copied` workaround went with the move to 0.9.1232.
- KY-97: a named `Shared` of a contract stored with `give` through a `ref` method's place is refused as a give out of a
  field. Open on 0.9.1232, this package's pin since 2026-12-25; 0.9.1126 and kama's dev at 0.9.1332 store it. The tests'
  `setStandIn` hands the stand-in through `handedOn`, whose result is moved in, until the bump past it.

Ids are `KGFX-<n>` and are permanent. **Next id: KGFX-1**

## Open

Nothing yet.
