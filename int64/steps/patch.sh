# Bring $S/<repo> to the release tag plus int64/patches/<repo>-*.patch, rewriting only the files
# that differ from what the tree has, so an incremental build stays one.
for repo in swift llvm-project wasi-libc swift-corelibs-foundation swift-foundation swift-foundation-icu swift-experimental-string-processing; do
  ls "$HERE"/patches/$repo-*.patch >/dev/null 2>&1 || continue
  [ "$repo" = swift ] || case " $(ls $S) " in *) [ -d "$S/$repo" ] || continue;; esac
  cd "$S/$repo"
  # A tree unpacked from an archive has new inodes; without this git would rewrite every file.
  git update-index -q --refresh || true
  git rev-parse -q --verify int64-base >/dev/null || git tag int64-base HEAD
  export GIT_INDEX_FILE=/tmp/index-$repo; rm -f $GIT_INDEX_FILE
  git read-tree int64-base
  for p in "$HERE"/patches/$repo-*.patch; do
    # "swift-" also begins the names of other repositories' patches.
    case "$repo/$(basename $p)" in swift/swift-corelibs*|swift/swift-experimental*|swift/swift-foundation*|swift-foundation/swift-foundation-icu*) continue;; esac
    git apply --cached "$p"; echo "applied $(basename $p)"
  done
  tree=$(git write-tree); unset GIT_INDEX_FILE
  new=$(git commit-tree $tree -p int64-base -m int64)
  git checkout -q -f $new; git diff --stat int64-base $new | tail -1
done
