---
name: rebase-after-squash-merge
description: "Rebase one or more branches in a PR stack after a branch in the stack was squash-merged into its target. Use when the user says: (1) my parent branch was squash merged, (2) rebase after squash merge, (3) rebase my PR stack, (4) my base branch was merged into main, (5) cherry-pick onto updated base after squash merge. Works for arbitrary stack depths — not just two branches."
---

# Rebase After Squash Merge

## Problem

In a PR stack (main ← A ← B ← C), when branch A is squash-merged into main, branches B and C still carry A's original commits. A naive `git rebase main` on B causes conflicts because git replays A's original commits on top of main which already contains them as a squash commit.

## Inputs

The user provides:
- **parent_branch**: The branch that was squash-merged (e.g. `A`)
- **target_branch**: The branch it was squash-merged into (usually `main`)
- **branches_to_rebase**: One or more child branches to rebase, in stack order (e.g. `B, C`)

If only one child branch is given, rebase just that one. If multiple are given, process them in order — each rebased branch becomes the new base for the next.

## Workflow

### For each branch in `branches_to_rebase` (in order):

#### 1. Find the divergence point from its old parent

```bash
git fetch origin
MERGE_BASE=$(git merge-base {old_parent} {branch})
```

For the first branch, `{old_parent}` is `parent_branch`. For subsequent branches, `{old_parent}` is the previous branch in the stack (pre-rebase ref).

#### 2. Cherry-pick unique commits onto the new base

```bash
git checkout {new_base} -b {branch}-rebased
git cherry-pick {MERGE_BASE}..{branch}
```

For the first branch, `{new_base}` is `target_branch` (e.g. `origin/main`). For subsequent branches, `{new_base}` is the just-rebased previous branch.

#### 3. Replace the old branch

```bash
git branch -m {branch} {branch}-old
git branch -m {branch}-rebased {branch}
```

#### 4. Verify

```bash
git log --oneline {new_base}..{branch}
```

Confirm only that branch's unique commits are present.

### After all branches are rebased

List the `-old` backup branches so the user can review and delete them when satisfied.

## Example: 3-branch stack

Stack: `main ← A ← B ← C`. Branch A is squash-merged into main.

```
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
- If the parent branch ref is no longer available locally, ask the user for the commit SHA where their branch diverged.
- Do NOT force-push or delete backup branches without the user's explicit approval.
- When processing a stack, always use the pre-rebase (`-old`) ref of the previous branch as `{old_parent}` for finding the merge-base of the next branch.
