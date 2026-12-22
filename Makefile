.PHONY: build install run test universal release-zip uninstall clean

build:
	./build.sh

install:
	./build.sh --install

run:
	./build.sh --install --run

test:
	./scripts/test.sh

universal:
	./build.sh --universal

release-zip:
	./build.sh --universal --zip

uninstall:
	./scripts/uninstall.sh

clean:
	rm -rf .build
