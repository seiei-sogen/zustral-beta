Test that a program cannot construct `RootCapability`, which `Zustral.Pervasive` exports as an opaque type. If it could, any module could make the capability that the entrypoint receives.
