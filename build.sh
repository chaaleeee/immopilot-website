#!/bin/sh
# Erzeugt aus index.html alle fertigen Seiten (Deutsch und jedes Thema mit eigener Adresse) und die sitemap.xml.
# Texte nur in index.html ändern, danach dieses Script ausführen. Braucht Google Chrome oder Chromium (sonst CHROME=/pfad setzen) und python3.
set -e
cd "$(dirname "$0")"
CHROME="${CHROME:-/Applications/Google Chrome.app/Contents/MacOS/Google Chrome}"
[ -x "$CHROME" ] || CHROME="$(command -v google-chrome || command -v chromium || ls /opt/pw-browsers/chromium 2>/dev/null || true)"
[ -n "$CHROME" ] || { echo "FEHLER: Chrome nicht gefunden"; exit 1; }
[ "$(id -u)" = 0 ] && NS=--no-sandbox || NS=
SEITEN="charges loyer heritage de de/nebenkosten de/mieterhoehung de/geerbt questions de/fragen questions/peinture-fin-de-bail de/fragen/streichen-nach-auszug questions/garantie-locative-charges de/fragen/kaution-nebenkosten questions/quand-augmenter-loyer de/fragen/wann-miete-erhoehen questions/loyer-maximum de/fragen/wie-hoch-miete questions/charges-locataire de/fragen/welche-nebenkosten-zahlt-mieter questions/garantie-locative de/fragen/kaution-hoehe-rueckgabe questions/loyer-impaye de/fragen/miete-kommt-nicht questions/resilier-bail de/fragen/mietvertrag-kuendigen questions/que-doit-contenir-bail de/fragen/was-gehoert-in-mietvertrag questions/declarer-loyers de/fragen/miete-versteuern"
# FAQ-Markup (FR) statisch in index.html schreiben, damit es ohne JavaScript lesbar ist
python3 - <<'PY'
import re, json, html
p='index.html'; s=open(p).read()
items=[]
for m in re.finditer(r'<summary data-fr="([^"]*)"[^>]*>.*?<p class="faq-a" data-fr="([^"]*)"', s, re.S):
    items.append({'@type':'Question','name':html.unescape(m.group(1)),'acceptedAnswer':{'@type':'Answer','text':html.unescape(m.group(2))}})
ld=json.dumps({'@context':'https://schema.org','@type':'FAQPage','inLanguage':'fr','mainEntity':items}, ensure_ascii=False)
s=re.sub(r'(<script type="application/ld\+json" id="faq-ld">).*?(</script>)', lambda m: m.group(1)+ld+m.group(2), s, flags=re.S)
open(p,'w').write(s); print('FAQ-Markup FR:', len(items), 'Fragen')
PY
TMP="$(mktemp -d)"; PORT=8765
cp -R img fonts "$TMP"/
for d in $SEITEN; do mkdir -p "$d" "$TMP/$d"; cp index.html "$TMP/$d/index.html"; done
(cd "$TMP" && exec python3 -m http.server $PORT --bind 127.0.0.1 >/dev/null 2>&1) &
SRV=$!
trap 'kill $SRV 2>/dev/null; rm -rf "$TMP"' EXIT
sleep 1
for d in $SEITEN; do
  { echo '<!DOCTYPE html>'; "$CHROME" --headless=new $NS --disable-gpu --virtual-time-budget=3000 --dump-dom "http://127.0.0.1:$PORT/$d/" 2>/dev/null; } > "$TMP/fertig.html"
  case $d in de*) L=de;; *) L=fr;; esac
  grep -q "<html lang=\"$L\"" "$TMP/fertig.html" && grep -q "rel=\"canonical\" href=\"https://immopilot.lu/$d/\"" "$TMP/fertig.html" && grep -q '</html>' "$TMP/fertig.html" || { echo "FEHLER: $d nicht erzeugt"; exit 1; }
  cp "$TMP/fertig.html" "$d/index.html"; echo "$d/ erzeugt"
done
python3 - <<'PY'
import datetime
W='https://immopilot.lu'; T=datetime.date.today().isoformat()
P=[('/','/de/','1.0'),('/charges/','/de/nebenkosten/','0.8'),('/loyer/','/de/mieterhoehung/','0.8'),('/heritage/','/de/geerbt/','0.8'),('/questions/','/de/fragen/','0.8'),
   ('/questions/peinture-fin-de-bail/','/de/fragen/streichen-nach-auszug/','0.7'),
   ('/questions/garantie-locative-charges/','/de/fragen/kaution-nebenkosten/','0.7'),
   ('/questions/quand-augmenter-loyer/','/de/fragen/wann-miete-erhoehen/','0.7'),
   ('/questions/loyer-maximum/','/de/fragen/wie-hoch-miete/','0.7'),
   ('/questions/charges-locataire/','/de/fragen/welche-nebenkosten-zahlt-mieter/','0.7'),
   ('/questions/garantie-locative/','/de/fragen/kaution-hoehe-rueckgabe/','0.7'),
   ('/questions/loyer-impaye/','/de/fragen/miete-kommt-nicht/','0.7'),
   ('/questions/resilier-bail/','/de/fragen/mietvertrag-kuendigen/','0.7'),
   ('/questions/que-doit-contenir-bail/','/de/fragen/was-gehoert-in-mietvertrag/','0.7'),
   ('/questions/declarer-loyers/','/de/fragen/miete-versteuern/','0.7')]
o='<?xml version="1.0" encoding="UTF-8"?>\n<urlset xmlns="http://www.sitemaps.org/schemas/sitemap/0.9"\n        xmlns:xhtml="http://www.w3.org/1999/xhtml">\n'
for fr,de,pr in P:
    for u in (fr,de):
        o+=f'  <url>\n    <loc>{W}{u}</loc>\n    <lastmod>{T}</lastmod>\n    <priority>{pr}</priority>\n'+''.join(f'    <xhtml:link rel="alternate" hreflang="{l}" href="{W}{x}"/>\n' for l,x in (('fr',fr),('de',de),('x-default',fr)))+'  </url>\n'
open('sitemap.xml','w').write(o+'</urlset>\n'); print('sitemap.xml:', len(P)*2, 'Adressen')
PY
