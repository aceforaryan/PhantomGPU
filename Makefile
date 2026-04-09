PREFIX ?= /usr/local
BINDIR ?= $(PREFIX)/bin

all:
	@echo "Nothing to build. Run 'sudo make install' to install."

install:
	install -d $(DESTDIR)$(BINDIR)
	install -m 755 phantom-gpu $(DESTDIR)$(BINDIR)/phantom-gpu

uninstall:
	rm -f $(DESTDIR)$(BINDIR)/phantom-gpu

.PHONY: all install uninstall
