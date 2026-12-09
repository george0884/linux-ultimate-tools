# Instala Linux Ultimate Tools como programa del sistema (lo usa el paquete .deb; en Arch y otras, a mano).
#   make install                      en /usr/local
#   make install PREFIX=/usr DESTDIR=… para empaquetar
# Para usarlo no hace falta: alcanza con bajar el script de tu distribución y ejecutarlo.
PREFIX ?= /usr/local
NOMBRE = linux-ultimate-tools
SCRIPTS = ubuntu-ultimate-tools.sh debian-ultimate-tools.sh arch-ultimate-tools.sh

all:

install:
	install -Dm755 empaquetado/$(NOMBRE) $(DESTDIR)$(PREFIX)/bin/$(NOMBRE)
	sed -i 's|/usr/share/$(NOMBRE)|$(PREFIX)/share/$(NOMBRE)|' $(DESTDIR)$(PREFIX)/bin/$(NOMBRE)
	install -d $(DESTDIR)$(PREFIX)/share/$(NOMBRE)
	install -m755 $(SCRIPTS) $(DESTDIR)$(PREFIX)/share/$(NOMBRE)/
	install -Dm644 empaquetado/$(NOMBRE).desktop $(DESTDIR)$(PREFIX)/share/applications/$(NOMBRE).desktop
	install -Dm644 empaquetado/$(NOMBRE).svg $(DESTDIR)$(PREFIX)/share/icons/hicolor/scalable/apps/$(NOMBRE).svg
	install -Dm644 empaquetado/$(NOMBRE).1 $(DESTDIR)$(PREFIX)/share/man/man1/$(NOMBRE).1

uninstall:
	rm -f $(DESTDIR)$(PREFIX)/bin/$(NOMBRE)
	rm -rf $(DESTDIR)$(PREFIX)/share/$(NOMBRE)
	rm -f $(DESTDIR)$(PREFIX)/share/applications/$(NOMBRE).desktop
	rm -f $(DESTDIR)$(PREFIX)/share/icons/hicolor/scalable/apps/$(NOMBRE).svg
	rm -f $(DESTDIR)$(PREFIX)/share/man/man1/$(NOMBRE).1

.PHONY: all install uninstall
