.PHONY: test lint miri staticlib clean

# Builds use Forge when it is on PATH (the buildlib forge tool installs it),
# and plain cargo otherwise.
CARGO ?= $(if $(shell command -v forge 2>/dev/null),forge,cargo)

# The workspace optimises expat for the differential tests, which run it millions
# of times. Its own tests take a second unoptimised, and far longer to optimise.
EXPAT_TEST := $(CARGO) test --locked -p expat --config profile.dev.package.expat.opt-level=0

test:
	$(CARGO) test --locked --workspace --exclude expat --all-features
	$(EXPAT_TEST) --all-features
	$(EXPAT_TEST)
	$(EXPAT_TEST) --no-default-features
	scripts/staticlib-check.sh
	scripts/capi-check.sh
	if [ "$$(uname -s)" = Linux ]; then scripts/runtests-check.sh && scripts/w3c-check.sh; fi

lint:
	CARGO_BUILD_WARNINGS=deny cargo check --locked --workspace --all-targets --all-features
	RUSTDOCFLAGS="-D warnings" cargo doc --locked --workspace --no-deps --all-features
	RUSTDOCFLAGS="-D warnings" cargo doc --locked -p expat --no-deps
	scripts/debt-check.sh
	scripts/verify-vendor.sh
	python3 scripts/gen_tables.py --check

miri:
	MIRIFLAGS=-Zmiri-strict-provenance cargo miri test --locked -p expat-capi
	MIRIFLAGS=-Zmiri-strict-provenance cargo miri test --locked -p expat --all-features

staticlib:
	scripts/build-staticlib.sh $(TARGET)

clean:
	@if test -L ./target || { test -e ./target && ! test -d ./target; }; then \
	  printf '%s\n' 'make clean: ./target must be a local build directory' >&2; exit 1; \
	fi
	rm -rf -- ./target
