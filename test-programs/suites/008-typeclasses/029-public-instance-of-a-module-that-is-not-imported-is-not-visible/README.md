Test that a public instance is visible only in the modules that import its module.

`Holder` declares the record `Held` and a public instance of `Shown` for it.
`Test` gets a `Held` from `Maker`, and imports nothing from `Holder`, so the
instance is not visible in `Test`.
