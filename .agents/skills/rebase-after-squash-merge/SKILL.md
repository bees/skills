---
name: rebase-after-squash-merge
description: "Rebase one or more branches in a PR stack after a branch in the stack was squash-merged into its target. Use when the user says: (1) my parent branch was squash merged, (2) rebase after squash merge, (3) rebase my PR stack, (4) my base branch was merged into main, (5) cherry-pick onto updated base after squash merge. Works for arbitrary stack depths — not just two branches. Can auto-detect the stack from git history."
---

# Rebase After Squash Merge

## Problem

In a PR stack (main ← A ← B ← C), when branch A is squash-merged into main, branches B and C still carry A's original commits. A naive `git rebase main` on B causes conflicts because git replays A's original commits on top of main which already contains them as a squash commit.

## Step 1: Infer the stack

The current branch is the target branch the user wants to update. Try to auto-detect the full picture before asking for input.

### Detect target_branch (where the squash merge landed)

Usually `main` or `master`. Confirm by checking which long-lived branch has new squash commits:

```bash
git fetch origin
TARGET=$(git symbolic-ref refs/remotes/origin/HEAD | sed 's@^refs/remotes/origin/@@')
```

### Detect parent_branch (the branch that was squash-merged)

Find local branches whose tips are ancestors of the current branch but whose commits are now also in `target_branch` (as a squash commit). Compare each candidate:

```bash
CURRENT=$(git branch --show-current)

# List local branches whose history overlaps with current branch
for branch in $(git branch --format='%(refname:short)' | grep -v "^${CURRENT}$" | grep -v "^${TARGET}$"); do
  # Is this branch an ancestor of (or shares merge-base with) current branch?
  MB=$(git merge-base "$branch" "$CURRENT" 2>/dev/null) || continue
  # Does target_branch contain the same tree changes as this branch?
  # Compare the diff this branch introduced vs what target has
  BRANCH_DIFF=$(git diff "$(git merge-base "$TARGET" "$branch")".."$branch" | git hash-object --stdin)
  TARGET_DIFF=$(git diff "$(git merge-base "$TARGET" "$branch")".."$TARGET" -- $(git diff --name-only "$(git merge-base "$TARGET" "$branch")".."$branch") | git hash-object --stdin)
  if [ "$BRANCH_DIFF" = "$TARGET_DIFF" ]; then
    echo "Squash-merged branch detected: $branch"
    PARENT_BRANCH="$branch"
    break
  fi
done
```

If this doesn't find a match, check if the user mentioned the parent branch name. If still unknown, ask the user.

### Detect branches_to_rebase

Find all local branches stacked on top of the parent branch, ordered by commit topology:

```bash
# Branches that contain parent_branch's tip in their history (i.e. built on top of it)
for branch in $(git branch --format='%(refname:short)' | grep -v "^${PARENT_BRANCH}$" | grep -v "^${TARGET}$"); do
  if git merge-base --is-ancestor "$PARENT_BRANCH" "$branch" 2>/dev/null; then
    echo "$branch"
  fi
done
```

Order them by distance from parent (closest first):

```bash
# Sort by commit count from parent_branch tip
for branch in $CANDIDATE_BRANCHES; do
  COUNT=$(git rev-list --count "${PARENT_BRANCH}".."$branch")
  echo "$COUNT $branch"
done | sort -n | awk '{print $2}'
```

### Confirm with the user

Present the inferred plan before executing:

```
Detected stack: main ← feature-a (squash-merged) ← feature-b ← feature-c
Branches to rebase onto main: feature-b, feature-c

Does this look right?
```

If inference fails at any step, stop and ask the user to specify:
- Which branch was squash-merged?
- Which branches need rebasing and in what order?

## Step 2: Rebase

For each branch in `branches_to_rebase` (in stack order):

### 2a. Find the divergence point from its old parent

```bash
MERGE_BASE=$(git merge-base {old_parent} {branch})
```

For the first branch, `{old_parent}` is `parent_branch`. For subsequent branches, `{old_parent}` is the previous branch in the stack (pre-rebase ref, i.e. `{prev}-old`).

### 2b. Cherry-pick unique commits onto the new base

```bash
git checkout {new_base} -b {branch}-rebased
git cherry-pick {MERGE_BASE}..{branch}
```

For the first branch, `{new_base}` is `target_branch` (e.g. `origin/main`). For subsequent branches, `{new_base}` is the just-rebased previous branch.

### 2c. Replace the old branch

```bash
git branch -m {branch} {branch}-old
git branch -m {branch}-rebased {branch}
```

### 2d. Verify

```bash
git log --oneline {new_base}..{branch}
```

Confirm only that branch's unique commits are present.

## Step 3: Cleanup

List the `-old` backup branches so the user can review and delete them when satisfied. Do NOT delete or force-push without explicit approval.

## Example: 3-branch stack

Stack: `main ← A ← B ← C`. Branch A is squash-merged into main.

```
Infer:
  target_branch = main
  parent_branch = A (detected: A's diff matches what's in main)
  branches_to_rebase = [B, C] (both descend from A, B is closer)

Rebase B:
  MERGE_BASE = merge-base(A, B)
  cherry-pick MERGE_BASE..B onto origin/main → B-rebased → rename to B

Rebase C:
  MERGE_BASE = merge-base(B-old, C)
  cherry-pick MERGE_BASE..C onto B → C-rebased → rename to C

Result: main ← B ← C (A's commits gone, only B and C's unique commits remain)
```

## Notes

- If cherry-pick hits conflicts, resolve them one at a time with `git cherry-pick --continue`.
- Always confirm the inferred plan with the user before rebasing.
- When processing a stack, always use the pre-rebase (`-old`) ref of the previous branch as `{old_parent}` for finding the merge-base of the next branch.
- Do NOT force-push or delete backup branches without the user's explicit approval.
