#!/usr/bin/env bash
# Convert one notes file to an A4 PDF with pandoc and Typst.
# usage: scripts/md2pdf.sh <in.md> <out.pdf> [image-cache-dir]
# The first "# " line becomes the PDF title. Set PANDOC to use a pandoc that is not on PATH.
set -euo pipefail
in=$1; out=$2; cache=${3:-.pdfbuild/img}
pandoc=${PANDOC:-pandoc}
mkdir -p "$cache" "$(dirname "$out")"; CACHE=$(cd "$cache" && pwd); export CACHE
work=$(mktemp -d); trap 'rm -rf "$work"' EXIT
tmp="$work/$(basename "$in")"

# Download remote images once into the cache, then point the copy at the local files.
{ grep -oE '!\[[^]]*\]\(https?://[^) ]+\)' "$in" || true; } | sed -E 's/.*\((.*)\)/\1/' | sort -u |
while read -r url; do
  f="$CACHE/$(basename "${url%%\?*}" | perl -pe 's/%[0-9A-Fa-f]{2}/_/g')"
  [ -s "$f" ] || curl -fsSL "$url" -o "$f" || echo "WARN: failed $url" >&2
done
perl -pe 's{!\[([^\]]*)\]\((https?://[^) ]+)\)}{my($a,$u)=($1,$2); $u=~s/\?.*//; $u=~s{.*/}{}; $u=~s/%[0-9A-Fa-f]{2}/_/g; "![$a]($ENV{CACHE}/$u)"}ge' "$in" > "$tmp"

# Use the first H1 (outside code blocks) as the title and drop it from the body.
title=$(perl -ne 'if (/^```|^~~~/) { $f = !$f; next } if (!$f && /^# (.*)/) { print $1; exit }' "$tmp")
perl -0pi -e 'my ($f,$d,$b)=(0,0,""); for my $l (split /^/) { if (!$d) { if ($l =~ /^(```|~~~)/) { $f = !$f } elsif (!$f && $l =~ /^# /) { $d = 1; next } } $b .= $l } $_ = $b' "$tmp"
# A list right after a "**Label**:" line needs a blank line before it.
perl -0pi -e 's/^(\*\*[^*\n]+\*\*:[^\n]*)\n([*-] )/$1\n\n$2/mg' "$tmp"

# Citations and $...$ math are off: the notes use "@" and "$" as plain text.
"$pandoc" "$tmp" -f markdown-citations-tex_math_dollars -o "$out" --pdf-engine=typst \
  --resource-path="$(dirname "$in")" --metadata title="$title" \
  -V papersize=a4 -V margin-x=2cm -V margin-y=2cm -V fontsize=10pt --toc --toc-depth=2
