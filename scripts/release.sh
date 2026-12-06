#!/bin/bash

# chmod +x ./scripts/release.sh

RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
NC='\033[0m'

print_success() { printf "${GREEN}✅ %s${NC}\n" "$1"; }
print_error()   { printf "${RED}❌ %s${NC}\n" "$1"; }
print_info()    { printf "${BLUE}%s${NC}\n" "$1"; }
print_warning() { printf "${YELLOW}⚠️  %s${NC}\n" "$1"; }

now() { perl -MTime::HiRes=time -e 'printf "%.3f\n", time'; }

# ============================================
# VALIDACIONES: SOLO ESLINT
# ============================================
echo ""
print_info "Running code quality validations..."
echo ""

print_info "1/1 Running lint..."
START_TIME=$(now)
if npm run lint; then
    END_TIME=$(now)
    ELAPSED=$(awk "BEGIN {printf \"%.2f\", $END_TIME - $START_TIME}")
    print_success "Lint: OK (${ELAPSED}s)"
else
    print_error "Lint: FAILED"
    exit 1
fi

echo ""
print_success "🎉 All validations passed successfully"
echo ""

# ============================================
# VALIDACIONES GIT
# ============================================
if ! git rev-parse --git-dir > /dev/null 2>&1; then
    print_error "You are not in a Git repository"
    exit 1
fi

if [[ -n $(git status -s) ]]; then
    print_warning "You have uncommitted changes"
    read -p "Do you want to continue anyway? (y/n): " -n 1 -r
    echo
    if [[ ! $REPLY =~ ^[Yy]$ ]]; then
        exit 1
    fi
fi

# ============================================
# PROCESO DE RELEASE
# ============================================
CURRENT_VERSION=$(node -p "require('./package.json').version")
print_info "Current version: ${CURRENT_VERSION}"

IFS='.' read -r -a VERSION_PARTS <<< "$CURRENT_VERSION"
MAJOR="${VERSION_PARTS[0]}"
MINOR="${VERSION_PARTS[1]}"
PATCH="${VERSION_PARTS[2]}"

echo ""
echo "What type of version do you want to release?"
echo "  1) Patch   (${MAJOR}.${MINOR}.$((PATCH + 1))) - Bug fixes"
echo "  2) Minor   (${MAJOR}.$((MINOR + 1)).0) - New features"
echo "  3) Major   ($((MAJOR + 1)).0.0) - Breaking changes"
echo ""
read -p "Select (1/2/3): " VERSION_TYPE

case $VERSION_TYPE in
    1) NEW_VERSION="${MAJOR}.${MINOR}.$((PATCH + 1))"; VERSION_NAME="patch" ;;
    2) NEW_VERSION="${MAJOR}.$((MINOR + 1)).0"; VERSION_NAME="minor" ;;
    3) NEW_VERSION="$((MAJOR + 1)).0.0"; VERSION_NAME="major" ;;
    *) print_error "Invalid option"; exit 1 ;;
esac

print_success "New version: ${NEW_VERSION}"

# Último release = último tag (si no hay tag, se toma todo el historial)
LAST_TAG=$(git describe --tags --abbrev=0 2>/dev/null || true)
if [ -z "$LAST_TAG" ]; then
    AVAILABLE_COMMITS=$(git rev-list --count HEAD)
    COMMIT_RANGE="HEAD"
else
    AVAILABLE_COMMITS=$(git rev-list --count "${LAST_TAG}..HEAD")
    COMMIT_RANGE="${LAST_TAG}..HEAD"
fi

if [ "$AVAILABLE_COMMITS" -eq 0 ]; then
    print_error "No new commits since last release (${LAST_TAG})"
    exit 1
fi

print_info "Available commits (unversioned): ${AVAILABLE_COMMITS}"
echo ""
print_info "Commits to include in CHANGELOG:"
git log "$COMMIT_RANGE" --pretty=format:"  %h - %s (%an)"
echo ""
echo ""

read -p "Are these commits correct? (y/n): " -n 1 -r
echo ""
if [[ ! $REPLY =~ ^[Yy]$ ]]; then
    print_warning "Operation cancelled"
    exit 1
fi

TODAY=$(date +%Y-%m-%d)

# ============================================
# AGRUPAR POR CARACTERÍSTICA (convención ":")
# ============================================
ADDED=""
FIXED=""
CHANGED=""
OTHER=""

COMMITS=$(git log "$COMMIT_RANGE" --pretty=format:"%s")
COMMIT_COUNT=$(git rev-list --count "$COMMIT_RANGE")

RELEASE_RE='^chore:[[:space:]]release|^chore\(release\):'
COMMIT_RE='^([A-Za-z]+)(\([^)]*\))?!?:[[:space:]]'

while IFS= read -r commit_msg; do
    [ -z "$commit_msg" ] && continue

    # Ignorar commits de release
    if [[ $commit_msg =~ $RELEASE_RE ]]; then
        continue
    fi

    TYPE="other"
    if [[ $commit_msg =~ $COMMIT_RE ]]; then
        TYPE=$(printf '%s' "${BASH_REMATCH[1]}" | tr '[:upper:]' '[:lower:]')
    fi

    case "$TYPE" in
        feat)                                         ADDED="${ADDED}- ${commit_msg}\n" ;;
        fix)                                          FIXED="${FIXED}- ${commit_msg}\n" ;;
        refactor|perf|style|docs|test|build|ci|chore) CHANGED="${CHANGED}- ${commit_msg}\n" ;;
        *)                                            OTHER="${OTHER}- ${commit_msg}\n" ;;
    esac
done <<< "$COMMITS"

CHANGELOG_ENTRY="## [${NEW_VERSION}] - ${TODAY}\n\n"
[ -n "$ADDED" ]   && CHANGELOG_ENTRY="${CHANGELOG_ENTRY}### Features\n${ADDED}\n"
[ -n "$CHANGED" ] && CHANGELOG_ENTRY="${CHANGELOG_ENTRY}### Changes\n${CHANGED}\n"
[ -n "$FIXED" ]   && CHANGELOG_ENTRY="${CHANGELOG_ENTRY}### Fixes\n${FIXED}\n"
[ -n "$OTHER" ]   && CHANGELOG_ENTRY="${CHANGELOG_ENTRY}### Other\n${OTHER}\n"
CHANGELOG_ENTRY="${CHANGELOG_ENTRY}---\n\n"

# Crear CHANGELOG si no existe
if [ ! -f CHANGELOG.md ]; then
    printf '# Changelog\n\nAll notable changes to this project will be documented in this file.\n\n' > CHANGELOG.md
fi

cp CHANGELOG.md CHANGELOG.md.bak
print_info "Backup created: CHANGELOG.md.bak"

# Insertar la nueva entrada antes de la primera versión existente
FIRST_VERSION_LINE=$(grep -n -m1 '^## \[[0-9]\+\.[0-9]\+\.[0-9]\+' CHANGELOG.md | cut -d: -f1 || true)

if [ -n "$FIRST_VERSION_LINE" ]; then
    head -n $((FIRST_VERSION_LINE - 1)) CHANGELOG.md > CHANGELOG.md.new
    printf '%b' "$CHANGELOG_ENTRY" >> CHANGELOG.md.new
    tail -n +"$FIRST_VERSION_LINE" CHANGELOG.md >> CHANGELOG.md.new
else
    cp CHANGELOG.md CHANGELOG.md.new
    printf '\n%b' "$CHANGELOG_ENTRY" >> CHANGELOG.md.new
fi
mv CHANGELOG.md.new CHANGELOG.md

print_success "CHANGELOG.md updated"

echo ""
print_info "CHANGELOG preview:"
echo "─────────────────────────────────────────"
head -n 40 CHANGELOG.md
echo "─────────────────────────────────────────"
echo ""

read -p "Do you want to continue with the release? (y/n): " -n 1 -r
echo
if [[ ! $REPLY =~ ^[Yy]$ ]]; then
    print_warning "Operation cancelled. Restoring backup..."
    mv CHANGELOG.md.bak CHANGELOG.md
    exit 1
fi

# Actualizar versión
npm version "$NEW_VERSION" --no-git-tag-version > /dev/null 2>&1
print_success "package.json updated to ${NEW_VERSION}"

# Commit y tag con convención ":"
git add CHANGELOG.md package.json package-lock.json
git commit -m "chore: release ${NEW_VERSION}"
git tag -a "v${NEW_VERSION}" -m "Release ${NEW_VERSION}"
print_success "Commit and tag created"

# Intento de push (atómico: rama y tags o nada)
attempt_push() {
    git push --atomic origin HEAD --tags
}

# Revertir el release local si el push falla
rollback_release() {
    print_warning "Reverting release ${NEW_VERSION}..."

    if git rev-parse "v${NEW_VERSION}" > /dev/null 2>&1; then
        git tag -d "v${NEW_VERSION}" > /dev/null
        print_success "Local tag v${NEW_VERSION} deleted"
    fi

    CURRENT_HEAD_MSG=$(git log -1 --pretty=%s)
    if [ "$CURRENT_HEAD_MSG" = "chore: release ${NEW_VERSION}" ]; then
        git reset --soft HEAD~1
        git reset > /dev/null 2>&1 || true
        print_success "Release commit removed"
    else
        print_warning "HEAD is not the release commit. Skipping commit reset."
    fi

    if [ -f CHANGELOG.md.bak ]; then
        mv CHANGELOG.md.bak CHANGELOG.md
        print_success "CHANGELOG.md restored from backup"
    fi

    npm version "$CURRENT_VERSION" --no-git-tag-version > /dev/null 2>&1
    print_success "Version restored to ${CURRENT_VERSION}"
    print_warning "Release reverted. Nothing was pushed."
}

PUSHED="no"

echo ""
read -p "Do you want to push the commit and tag to remote? (y/n): " -n 1 -r
echo
if [[ $REPLY =~ ^[Yy]$ ]]; then
    PUSH_OK=0
    while [ "$PUSH_OK" -eq 0 ]; do
        if attempt_push; then
            PUSH_OK=1
            PUSHED="yes"
            print_success "Pushed to remote repository"
            break
        fi

        print_error "Push failed. The release exists only locally."
        echo ""
        echo "What do you want to do?"
        echo "  1) Retry push"
        echo "  2) Revert release (restore CHANGELOG backup and previous version)"
        echo "  3) Keep the release locally and exit (push manually later)"
        echo ""
        read -p "Select (1/2/3): " PUSH_ACTION

        case $PUSH_ACTION in
            1) print_info "Retrying push..." ;;
            2) rollback_release; exit 1 ;;
            3) print_warning "Release kept locally. Push manually later: git push origin HEAD --tags"; break ;;
            *) print_warning "Invalid option" ;;
        esac
    done
else
    print_warning "Remember to push the commit and tag later"
fi

rm -f CHANGELOG.md.bak

echo ""
print_success "🎉 Release ${NEW_VERSION} completed successfully!"
echo ""
print_info "Summary:"
echo "  • Version: ${CURRENT_VERSION} → ${NEW_VERSION}"
echo "  • Commits included: ${COMMIT_COUNT}"
echo "  • Tag: v${NEW_VERSION}"
echo "  • Commit: chore: release ${NEW_VERSION}"
echo "  • Pushed: ${PUSHED}"
echo ""
