load "$BATS_TEST_DIRNAME/../test_helper/bats-support/load"
load "$BATS_TEST_DIRNAME/../test_helper/bats-assert/load"

setup() {
  export DK_ROOT="$(cd "$BATS_TEST_DIRNAME/../.." && pwd)"
  export DK="$DK_ROOT/dk.sh"
}

@test "dk build -h: 显示用法，退出 0" {
  run "$DK" build -h
  assert_success
  assert_output --partial "用法"
}
