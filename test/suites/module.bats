load "$BATS_TEST_DIRNAME/../test_helper/bats-support/load"
load "$BATS_TEST_DIRNAME/../test_helper/bats-assert/load"

setup() {
  export DK_ROOT="$(cd "$BATS_TEST_DIRNAME/../.." && pwd)"
  export DK="$DK_ROOT/dk.sh"
}

@test "dk module 无参数: 显示帮助并退出 0" {
  run "$DK" module
  assert_success
  assert_output --partial "用法"
}

@test "dk module help: 列出子命令" {
  run "$DK" module help
  assert_success
  assert_output --partial "auto"
  assert_output --partial "edit"
  assert_output --partial "trans"
}

@test "dk module list: 等价 help，退出 0" {
  run "$DK" module list
  assert_success
  assert_output --partial "用法"
}

@test "dk module 未知子命令: 退出 1" {
  run "$DK" module foo_unknown_xyz
  assert_failure
}
