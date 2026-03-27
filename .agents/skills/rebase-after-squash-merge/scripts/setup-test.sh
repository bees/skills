#!/usr/bin/env bash
set -euo pipefail

# Creates a test repo simulating a 3-branch PR stack where the base branch
# has been squash-merged into main. Leaves the repo in the state an agent
# would encounter it, with a TASK.md describing what needs to be done.
#
# Usage: ./setup-test.sh [directory]
#   If no directory is given, creates a temp directory.

TEST_DIR="${1:-$(mktemp -d)}"
mkdir -p "$TEST_DIR"
cd "$TEST_DIR"

git init --initial-branch main
git commit --allow-empty -m "initial commit"

# --- main ---
echo "base" > file.txt
git add file.txt && git commit -m "main: add base file"

# --- feature-a: 2 commits ---
git checkout -b feature-a
echo "a1" >> file.txt && git add file.txt && git commit -m "A: first change"
echo "a2" >> file.txt && git add file.txt && git commit -m "A: second change"

# --- feature-b: 2 commits on top of feature-a ---
git checkout -b feature-b
echo "b1" > b.txt && git add b.txt && git commit -m "B: add b.txt"
echo "b2" >> b.txt && git add b.txt && git commit -m "B: update b.txt"

# --- feature-c: 1 commit on top of feature-b ---
git checkout -b feature-c
echo "c1" > c.txt && git add c.txt && git commit -m "C: add c.txt"

# --- Squash merge feature-a into main ---
git checkout main
git merge --squash feature-a
git commit -m "squash merge feature-a"

# Leave on feature-c (the branch the agent would likely be working on)
git checkout feature-c

# --- Write the task prompt for the agent ---
cat > TASK.md << 'EOF'
# Task: Rebase PR stack after squash merge

## Situation

This repo has a PR stack: `main ← feature-a ← feature-b ← feature-c`

Branch `feature-a` has been squash-merged into `main`. Branches `feature-b` and
`feature-c` still carry the original commits from `feature-a` and need to be
rebased.

## What you need to do

Rebase `feature-b` and `feature-c` so the stack becomes: `main ← feature-b ← feature-c`

- `feature-b` should contain only its 2 unique commits on top of `main`
- `feature-c` should contain only its 1 unique commit on top of `feature-b`
- All file contents must be preserved correctly

The parent branch that was squash-merged is `feature-a`.

## Validation

When done, run: `bash validate.sh`
EOF

# --- Write the validation script ---
cat > validate.sh << 'VALIDATE'
#!/usr/bin/env bash
set -euo pipefail

PASS=true
TOTAL=0
PASSED=0

check() {
  TOTAL=$((TOTAL + 1))
  if eval "$2"; then
    echo "PASS: $1"
    PASSED=$((PASSED + 1))
  else
    echo "FAIL: $1"
    PASS=false
  fi
}

# 1. feature-b has exactly 2 commits on main
B_COUNT=$(git rev-list --count main..feature-b 2>/dev/null || echo 0)
check "feature-b has 2 unique commits on main" '[ "$B_COUNT" -eq 2 ]'

# 2. feature-c has exactly 1 commit on feature-b
C_COUNT=$(git rev-list --count feature-b..feature-c 2>/dev/null || echo 0)
check "feature-c has 1 unique commit on feature-b" '[ "$C_COUNT" -eq 1 ]'

# 3. feature-b is based on main (main is ancestor of feature-b)
check "feature-b is based on main" 'git merge-base --is-ancestor main feature-b'

# 4. feature-c is based on feature-b
check "feature-c is based on feature-b" 'git merge-base --is-ancestor feature-b feature-c'

# 5. file.txt on feature-c contains feature-a's changes (via main squash)
git checkout feature-c --quiet 2>/dev/null
check "file.txt has base content" 'grep -q "base" file.txt'
check "file.txt has feature-a changes" 'grep -q "a2" file.txt'

# 6. feature-b's files are correct
git checkout feature-b --quiet 2>/dev/null
check "b.txt exists on feature-b" '[ -f b.txt ]'
check "b.txt has correct content" 'grep -q "b2" b.txt'

# 7. feature-c's files are correct
git checkout feature-c --quiet 2>/dev/null
check "c.txt exists on feature-c" '[ -f c.txt ]'
check "c.txt has correct content" 'grep -q "c1" c.txt'
check "b.txt also exists on feature-c" '[ -f b.txt ]'

# 8. No feature-a commits in feature-b's history on top of main
B_MESSAGES=$(git log --oneline main..feature-b --format=%s)
check "feature-b has no feature-a commit messages" '! echo "$B_MESSAGES" | grep -q "^A:"'

echo ""
echo "$PASSED/$TOTAL checks passed"

if [ "$PASS" = true ]; then
  echo "RESULT: ALL PASSED"
  exit 0
else
  echo "RESULT: SOME FAILED"
  exit 1
fi
VALIDATE
chmod +x validate.sh

echo "Test repo created at: $TEST_DIR"
echo ""
echo "To test an agent:"
echo "  1. Point the agent at $TEST_DIR"
echo "  2. Have it read TASK.md"
echo "  3. After it finishes, run: cd $TEST_DIR && bash validate.sh"
