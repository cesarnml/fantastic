all: bin/smcread bin/fanwrite
bin/%: %.c smc.h
	@mkdir -p bin
	clang -O2 -Wall -Wextra -Wno-unused-function -framework IOKit $< -o $@
