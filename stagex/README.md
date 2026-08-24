# StageX build

This StageX `user` package builds the Linux Wownero wallet C API from source.
It locks the wrapper, Wownero core, Wownero seed library, Boost 1.86, every
nested source, Unbound, and the direct StageX images. Compilation runs without
networking. Boost 1.86 matches the compatibility pin in the Nix build; current
Boost releases have removed Asio interfaces used by this Wownero revision.

Use StageX commit `9bdf430d09ce2ba53932df0182faef00d4feecd1`:

```sh
cp -R stagex /path/to/stagex/packages/user/stack-wallet-cs-wownero
cd /path/to/stagex
git add packages/user/stack-wallet-cs-wownero
make fetch PKG=stack-wallet-cs-wownero
make user-stack-wallet-cs-wownero NOCACHE=1
python3 src/package-digests.py user-stack-wallet-cs-wownero
```

Build from clean checkouts on two independent builders and compare the OCI
manifest digest. The StageX artifact targets musl Linux and is independent of
the glibc-linked Nix artifact.
