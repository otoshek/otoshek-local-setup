# Linux additions to otoshek-setup.env
# "open" works as on a Mac: open <address>, or open -e <file> for a text editor
open() {
  if [ "$1" = -e ] && command -v gnome-text-editor >/dev/null; then (gnome-text-editor "$2" >/dev/null 2>&1 &)
  elif [ "$1" = -e ]; then (xdg-open "$2" >/dev/null 2>&1 &)
  else (xdg-open "$1" >/dev/null 2>&1 &); fi
}
# Firefox has its own certificate list, which exists only after Firefox has been opened once. mkcert needs no password here,
# because linux-setup.sh already added the certificate to the system.
trust_in_browsers() {
  if command -v firefox >/dev/null && [ -z "$(find ~/.mozilla/firefox ~/.config/mozilla/firefox ~/snap/firefox/common -name cert9.db 2>/dev/null | head -1)" ]; then
    timeout 20 firefox --headless about:blank >/dev/null 2>&1
  fi
  mkcert -install 2>&1 | grep -v '^$'
}
