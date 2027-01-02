load "$BATS_TEST_DIRNAME/../test_helper/bats-support/load"
load "$BATS_TEST_DIRNAME/../test_helper/bats-assert/load"

setup() {
  export DK_ROOT="$(cd "$BATS_TEST_DIRNAME/../.." && pwd)"
  export DK="$DK_ROOT/dk.sh"
}

@test "dk info 未知模块: 退出 1" {
  run "$DK" info nonexistent_xyz_999
  assert_failure
}

@test "dk info c: 若已注册则输出详情" {
  [ -f "$DK_ROOT/modules.json" ] || skip "无索引"
  command -v jq >/dev/null 2>&1 || skip "jq 未装"
  jq -e '.tools.c' "$DK_ROOT/modules.json" >/dev/null 2>&1 || skip "c 未注册"
  run "$DK" info c
  assert_success
  assert_output --partial "c"
}
