# Translating Linux Ultimate Tools

Linux Ultimate Tools is written in Spanish, and each language is one file in [`idiomas/`](idiomas/): `en.po` is
English. Anything not translated yet shows up in English (and, if it isn't in English either, in Spanish), so a
language can start small. Once its file is there, it appears in the **L) 🌐 Idioma / Language** option of the main
menu; nothing else has to change.

You don't need to know how to program:

1. Copy [`linux-ultimate-tools.pot`](idiomas/linux-ultimate-tools.pot) to `xx.po`, where `xx` is your language code
   (`pt`, `fr`, `de`...). With gettext installed, `bash idiomas.sh xx` does it for you.
2. Open it with [Poedit](https://poedit.net/) or any text editor, and fill in the `msgstr` lines. If you don't read
   Spanish, keep `en.po` open next to it: the texts are in the same order.
3. Send it in a [pull request](https://github.com/george0884/linux-ultimate-tools/pulls), or attach it to an
   [issue](https://github.com/george0884/linux-ultimate-tools/issues).

Three things to keep as they are:

- `%s`: the script puts a name, a number or a size there. Keep as many as the original, in the same order.
- The emoji at the start of menu options, so every language looks the same.
- Names of programs, commands and files (GRUB, Ventoy, `ubuntu-ultimate-tools.sh`...).

To try it: `bash armar.sh` puts the translations inside the three scripts, then
`./ubuntu-ultimate-tools.sh --idioma xx` (or choose it with **L** in the main menu).

The script is being translated in stages: today the main menu, the header, the goodbye, the first-run notice,
the update option, the boot menu and the systems and USB menu are ready, and each new version adds more screens.
`bash idiomas.sh` brings every language up to date with the new texts.
