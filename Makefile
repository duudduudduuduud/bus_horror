.PHONY: test check fmt build sourcemap serve

test:
	lune run scripts/test_runner

check:
	selene src
	selene --config tests/selene.toml tests
	stylua --check src tests scripts

fmt:
	stylua src tests scripts

sourcemap:
	rojo sourcemap default.project.json -o sourcemap.json

build:
	rojo build default.project.json -o bus_horror.rbxlx

serve:
	rojo serve default.project.json
