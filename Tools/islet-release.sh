#!/bin/zsh
# SPDX-License-Identifier: GPL-3.0-or-later
#
# Islet's versions. Each is named by its date, 2026.12.21 (a second one that
# day is 2026.12.21.2), tagged islet-2026.12.21, and released on GitHub with
# its section of NOVEDADES.md as the notes.
#
#   Tools/islet-release.sh               what personal has that no version has yet
#   Tools/islet-release.sh new           cut today's version, on this Mac only:
#                                        NOVEDADES.md's "Sin publicar" becomes its
#                                        section, ISLET_VERSION names it, then a
#                                        commit and an annotated tag
#   Tools/islet-release.sh publish       push personal to GitHub's main, then each
#                                        islet-* tag GitHub lacks and its release;
#                                        asks first, unless given --yes
#   Tools/islet-release.sh notes VERSION the notes that version's release gets
#
# The v3.4.6 kind of tag is Vorssaint's, fetched from upstream. This script
# pushes islet-* tags by name and nothing else: never `git push --tags`.
set -euo pipefail
cd "${0:A:h}/.."

REPO="Fendrar/islet"
BRANCH="refs/heads/personal"
NOTES="NOVEDADES.md"
UNRELEASED="Sin publicar"

die() { print -u2 -r -- "islet-release: $*"; exit 1 }

# The body of NOVEDADES.md's "## <name>" section, without blank lines around it.
section() {
    awk -v name="$1" '
        /^## / { if (found) exit; found = ($0 == "## " name); next }
        found { lines[++n] = $0 }
        END {
            first = 1; while (first <= n && lines[first] ~ /^[[:space:]]*$/) first++
            last = n; while (last >= first && lines[last] ~ /^[[:space:]]*$/) last--
            for (i = first; i <= last; i++) print lines[i]
        }' "$NOTES"
}

# Islet's tags, oldest first.
islet_tags() { git tag -l 'islet-[0-9]*' --sort=v:refname }

# A release's notes: its section, with links to the repository's files made
# whole at its tag (a release page has no folder for CHANGELOG.md to sit in),
# and where to see everything that changed since the version before.
release_notes() {
    local version="$1" tag="islet-$1" body previous
    body="$(section "$version")"
    [[ -n "$body" ]] || die "$NOTES no tiene sección para $version"
    print -r -- "$body" | sed -E "s#\]\(([A-Za-z0-9_./-]+\.md)\)#](https://github.com/$REPO/blob/$tag/\1)#g"
    previous="$(islet_tags | awk -v tag="$tag" '$0 == tag { print prev; exit } { prev = $0 }')"
    print
    if [[ -n "$previous" ]]; then
        print -r -- "**Cambios desde ${previous#islet-}:** https://github.com/$REPO/compare/$previous...$tag"
        print
    fi
    print -r -- "Islet se compila desde el código con \`./build.sh --personal --install\`; ver el [README](https://github.com/$REPO#compilar-e-instalar)."
}

show_status() {
    local last range="$BRANCH" commits pending
    last="$(islet_tags | tail -1)"
    if [[ -n "$last" ]]; then
        print -r -- "Última versión: ${last#islet-} ($(git log -1 --format=%cs "$last"))"
        range="$last..$BRANCH"
    else
        print "Aún no hay versiones."
    fi
    commits="$(git log --first-parent --format='  %h %<(100,trunc)%s' "$range" --)"
    if [[ -n "$commits" ]]; then
        print -r -- "Commits sin publicar ($(print -r -- "$commits" | wc -l | tr -d ' ')):"
        print -r -- "$commits"
    else
        print "Ningún commit nuevo en personal."
    fi
    print
    pending="$(section "$UNRELEASED")"
    if [[ -n "$pending" ]]; then
        print -r -- "«${UNRELEASED}» en ${NOTES}:"
        print -r -- "$pending"
    else
        print -r -- "«$UNRELEASED» está vacío en $NOTES."
    fi
}

cut_version() {
    local base version n=2 updated
    [[ "$(git symbolic-ref -q HEAD)" == "$BRANCH" ]] || die "cambia antes a la rama personal"
    [[ -z "$(git status --porcelain)" ]] || die "hay cambios sin commitear"
    [[ -n "$(section "$UNRELEASED")" ]] \
        || die "«${UNRELEASED}» está vacío en ${NOTES}: anota antes qué trae la versión"
    base="$(/usr/libexec/PlistBuddy -c 'Print :CFBundleShortVersionString' Resources/Info.plist)"
    version="$(date +%Y.%m.%d)"
    if git rev-parse -q --verify "refs/tags/islet-$version" >/dev/null; then
        while git rev-parse -q --verify "refs/tags/islet-$version.$n" >/dev/null; do (( n += 1 )); done
        version="$version.$n"
    fi
    # The unreleased notes become this version's section, under an empty
    # "Sin publicar" kept for what comes next.
    updated="$(awk -v unreleased="## $UNRELEASED" -v version="$version" -v base="$base" '
        $0 == unreleased && !done {
            print; print ""; print "## " version; print ""; print "Basada en Vorssaint " base "."; print ""
            done = 1; skipping = 1; next
        }
        skipping && /^[[:space:]]*$/ { next }
        { skipping = 0; print }' "$NOTES")"
    print -r -- "$updated" > "$NOTES"
    print -r -- "$version" > ISLET_VERSION
    git add -- "$NOTES" ISLET_VERSION
    git commit -q -m "Islet $version" -m "Basada en Vorssaint $base."
    git tag -a "islet-$version" -m "Islet $version (basada en Vorssaint $base)"
    print -r -- "Islet ${version}: commit y tag islet-$version creados, solo en este Mac."
    print "Para subirla a GitHub: Tools/islet-release.sh publish"
}

publish() {
    local assume_yes=0 ahead tag latest answer
    local -a tags remote_tags released to_push to_release refspecs
    [[ "${1:-}" == --yes ]] && assume_yes=1
    command -v gh >/dev/null || die "hace falta gh (GitHub CLI)"
    git fetch -q origin
    git merge-base --is-ancestor refs/remotes/origin/main "$BRANCH" \
        || die "main en GitHub tiene commits que personal no tiene; tráelos antes"
    tags=(${(f)"$(islet_tags)"})
    (( ${#tags} )) || die "no hay ninguna versión; créala con: Tools/islet-release.sh new"
    remote_tags=(${(f)"$(git ls-remote --tags --refs origin 'islet-*' | awk '{ sub("refs/tags/", "", $2); print $2 }')"})
    released=(${(f)"$(gh release list -R "$REPO" --limit 500 --json tagName --jq '.[].tagName')"})
    for tag in $tags; do
        git merge-base --is-ancestor "$tag" "$BRANCH" || die "$tag no está en personal"
        if (( ! ${remote_tags[(Ie)$tag]} )); then to_push+=("$tag"); refspecs+=("refs/tags/$tag"); fi
        if (( ! ${released[(Ie)$tag]} )); then
            [[ -n "$(section "${tag#islet-}")" ]] || die "$NOTES no tiene sección para ${tag#islet-}"
            to_release+=("$tag")
        fi
    done
    ahead="$(git rev-list --count "refs/remotes/origin/main..$BRANCH")"
    if (( ahead == 0 && ${#to_push} == 0 && ${#to_release} == 0 )); then
        print "GitHub ya está al día."
        return
    fi
    print -r -- "Se publicará en github.com/${REPO}:"
    if (( ahead )); then print -r -- "  main ← personal ($ahead commits)"; fi
    if (( ${#to_push} )); then print -r -- "  tags: ${to_push[*]}"; fi
    if (( ${#to_release} )); then print -r -- "  releases: ${to_release[*]}"; fi
    if (( ! assume_yes )); then
        read -r "answer?¿Publicar? [s/N] "
        [[ "$answer" == [sSyY]* ]] || die "no se ha publicado nada"
    fi
    if (( ahead )); then git push origin "${BRANCH}:refs/heads/main"; fi
    if (( ${#refspecs} )); then git push origin "${refspecs[@]}"; fi
    # Oldest first, so the list reads in order and only the newest is Latest.
    latest="${tags[-1]}"
    for tag in $to_release; do
        release_notes "${tag#islet-}" | gh release create "$tag" -R "$REPO" --verify-tag \
            --title "Islet ${tag#islet-}" --notes-file - \
            --latest="$([[ "$tag" == "$latest" ]] && print true || print false)"
    done
    print -r -- "Listo: https://github.com/$REPO/releases"
}

case "${1:-status}" in
    status)  show_status ;;
    new)     cut_version ;;
    publish) shift; publish "$@" ;;
    notes)   [[ -n "${2:-}" ]] || die "uso: Tools/islet-release.sh notes AAAA.MM.DD"
             release_notes "$2" ;;
    *)       die "uso: Tools/islet-release.sh [status | new | publish [--yes] | notes AAAA.MM.DD]" ;;
esac
