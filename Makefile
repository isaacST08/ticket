

all: host aarch64-unknown-linux-musl armv7-unknown-linux-gnueabihf armv7-unknown-linux-musleabihf

nix:
	nix build

host:
	cargo build --release

armv7-unknown-linux-gnueabihf:
	cargo zigbuild --release --target armv7-unknown-linux-gnueabihf

armv7-unknown-linux-musleabihf:
	cargo zigbuild --release --target armv7-unknown-linux-musleabihf

aarch64-unknown-linux-musl:
	cargo zigbuild --release --target aarch64-unknown-linux-musl

