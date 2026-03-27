#!/usr/bin/env bash
set -euo pipefail

# Test: rebase a 3-branch PR stack after squash merge
# Stack: main ← feature-a ← feature-b ← feature-c
# Simulates: feature-a gets squash-merged into main, then rebase b and c

TEST_DIR=$(mktemp -d)
echo "==> Test repo at: $TEST_DIR"
cd "$TEST_DIR"

git init --initial-branch main
git commit --allow-empty -m "initial commit"

# --- Build the stack ---

# main: add base file
echo "base" > file.txt
git add file.txt && git commit -m "main: add base file"

# feature-a: 2 commits
git checkout -b feature-a
echo "a1" >> file.txt && git add file.txt && git commit -m "A: first change"
echo "a2" >> file.txt && git add file.txt && git commit -m "A: second change"

# feature-b: 2 commits on top of feature-a
git checkout -b feature-b
echo "b1" > b.txt && git add b.txt && git commit -m "B: add b.txt"
echo "b2" >> b.txt && git add b.txt && git commit -m "B: update b.txt"

# feature-c: 1 commit on top of feature-b
git checkout -b feature-c
echo "c1" > c.txt && git add c.txt && git commit -m "C: add c.txt"

# --- Simulate squash merge of feature-a into main ---
git checkout main
git merge --squash feature-a
git commit -m "squash merge feature-a"

echo ""
echo "==> Setup complete. Branch state:"
echo "--- main ---"
git log --oneline main
echo "--- feature-b (still based on feature-a) ---"
git log --oneline feature-b
echo "--- feature-c (still based on feature-b) ---"
git log --oneline feature-c

# --- Rebase feature-b onto main ---
echo ""
echo "==> Rebasing feature-b onto main..."

MERGE_BASE_B=$(git merge-base feature-a feature-b)
echo "  merge-base(feature-a, feature-b) = $MERGE_BASE_B"

git checkout main -b feature-b-rebased
git cherry-pick "$MERGE_BASE_B"..feature-b

git branch -m feature-b feature-b-old
git branch -m feature-b-rebased feature-b

echo "--- feature-b (rebased) ---"
git log --oneline main..feature-b

# --- Rebase feature-c onto rebased feature-b ---
echo ""
echo "==> Rebasing feature-c onto feature-b..."

MERGE_BASE_C=$(git merge-base feature-b-old feature-c)
echo "  merge-base(feature-b-old, feature-c) = $MERGE_BASE_C"

git checkout feature-b -b feature-c-rebased
git cherry-pick "$MERGE_BASE_C"..feature-c

git branch -m feature-c feature-c-old
git branch -m feature-c-rebased feature-c

echo "--- feature-c (rebased) ---"
git log --oneline feature-b..feature-c

# --- Validate ---
echo ""
echo "==> Validation:"

B_COUNT=$(git rev-list --count main..feature-b)
C_COUNT=$(git rev-list --count feature-b..feature-c)

PASS=true

if [ "$B_COUNT" -ne 2 ]; then
  echo "FAIL: feature-b should have 2 commits on main, got $B_COUNT"
  PASS=false
else
  echo "PASS: feature-b has 2 unique commits on main"
fi

if [ "$C_COUNT" -ne 1 ]; then
  echo "FAIL: feature-c should have 1 commit on feature-b, got $C_COUNT"
  PASS=false
else
  echo "PASS: feature-c has 1 unique commit on feature-b"
fi

# Check file contents are correct
git checkout feature-c
if [ ! -f b.txt ] || [ ! -f c.txt ]; then
  echo "FAIL: missing expected files on feature-c"
  PASS=false
else
  echo "PASS: feature-c has b.txt and c.txt"
fi

if grep -q "a2" file.txt 2>/dev/null; then
  echo "PASS: feature-c has feature-a's changes (via main's squash commit)"
else
  echo "FAIL: feature-c is missing feature-a's changes"
  PASS=false
fi

echo ""
if [ "$PASS" = true ]; then
  echo "==> ALL TESTS PASSED"
else
  echo "==> SOME TESTS FAILED"
  exit 1
fi

# Cleanup
rm -rf "$TEST_DIR"
