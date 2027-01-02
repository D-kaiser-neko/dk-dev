load "$BATS_TEST_DIRNAME/../test_helper/bats-support/load"
load "$BATS_TEST_DIRNAME/../test_helper/bats-assert/load"

setup() {
  export DK_ROOT="$(cd "$BATS_TEST_DIRNAME/../.." && pwd)"
  export DK="$DK_ROOT/dk.sh"
}

@test "dk list help: 退出 0 且输出含用法" {
  run "$DK" list help
  assert_success
  assert_output --partial "用法"
}

@test "dk list 未知参数: 退出 1" {
  run "$DK" list foo_unknown_xyz
  assert_failure
}

@test "dk list: 若索引存在则输出包含表头" {
  [ -f "$DK_ROOT/modules.json" ] || skip "modules.json 不存在"
  run "$DK" list
  assert_success
  assert_output --partial "ID"
}
