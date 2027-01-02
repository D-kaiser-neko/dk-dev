load "$BATS_TEST_DIRNAME/../test_helper/bats-support/load"
load "$BATS_TEST_DIRNAME/../test_helper/bats-assert/load"

setup() {
  export DK_ROOT="$(cd "$BATS_TEST_DIRNAME/../.." && pwd)"
  export DK="$DK_ROOT/dk.sh"
}

@test "dk status: 输出包含各检查节" {
  run "$DK" status
  [ "$status" -le 2 ]
  assert_output --partial "环境依赖"
  assert_output --partial "索引一致性"
}
