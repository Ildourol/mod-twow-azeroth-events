# Known limitations

- Source parity on the two core branches does not establish binary or runtime compatibility. See the [validation report](VALIDATION_REPORT.md) for exact evidence and missing checks.
- The module exposes the loaded native schedule. Existing core GM commands may change its in-memory timestamps. The native scheduler can supersede an immediate module operation. No automatic native event hold, delayed request queue, or temporary enablement is provided.
- Status does not include precise activation times or ownership for changes made by the core or another command handler. History covers module attempts only and clears on restart. The client catalogue fetch is bounded and may reflect native changes between pages.
- Some stock rows have partial origin or dependency evidence. Custom IDs get conservative read-only fallback. A stock-looking row does not establish the absence of DB overrides or external Eluna callbacks. Audit those separately before enabling lifecycle operations on a customized realm.
- The in-game core may reject authorized-looking chat before the module handler runs. The addon reports unavailable state when it cannot complete a correlated request. Server console execution is outside the module interface.
