#!/bin/bash
set -euo pipefail
umask 077

simulator=${1:?Pass an iOS simulator UDID.}
export TOPICS_TEST_WORKSPACE_FIXTURE=${TOPICS_TEST_WORKSPACE_FIXTURE:-}
export TOPICS_TEST_WORKSPACE_INTEGRATION=${TOPICS_TEST_WORKSPACE_INTEGRATION:-0}
export TOPICS_TEST_SHOP_HERO=${TOPICS_TEST_SHOP_HERO:-0}
export TOPICS_TEST_SHOP_SCENE=${TOPICS_TEST_SHOP_SCENE:-}
export TOPICS_TEST_PRODUCT_RATING_AUTOMATIC=${TOPICS_TEST_PRODUCT_RATING_AUTOMATIC:-0}
export TOPICS_TEST_USER_CONTEXT=${TOPICS_TEST_USER_CONTEXT:-0}
set --
if [[ -n "$TOPICS_TEST_WORKSPACE_FIXTURE" ]]; then
  if [[ "$TOPICS_TEST_WORKSPACE_FIXTURE" != /* ]]; then
    TOPICS_TEST_WORKSPACE_FIXTURE="$PWD/$TOPICS_TEST_WORKSPACE_FIXTURE"
  fi
  if [[ "$TOPICS_TEST_WORKSPACE_INTEGRATION" == 1 ]]; then
    set -- "$@" -only-testing:ChatFlowUITests/ChatFlowTests/test21WorkspaceTabIntegration
  fi
  if [[ "$TOPICS_TEST_SHOP_HERO" == 1 ]]; then
    set -- "$@" -only-testing:ChatFlowUITests/ChatFlowTests/test22ShopHero
  fi
  if [[ "$TOPICS_TEST_PRODUCT_RATING_AUTOMATIC" == 1 ]]; then
    set -- "$@" -only-testing:ChatFlowUITests/ChatFlowTests/test23SwiftAutomaticRating \
      -only-testing:ChatFlowUITests/ChatFlowTests/test24ObjectiveCAutomaticRating
  fi
  if [[ "$#" == 0 ]]; then
    set -- -only-testing:ChatFlowUITests/ChatFlowTests/test20WorkspaceHero
  fi
else
  export TOPICS_TEST_APP_KEY=${TOPICS_TEST_APP_KEY:?Supply your sandbox app’s publishable key.}
  if [[ "$TOPICS_TEST_USER_CONTEXT" == 1 ]]; then
    set -- -only-testing:ChatFlowUITests/ChatFlowTests/test05SwiftUserContext \
      -only-testing:ChatFlowUITests/ChatFlowTests/test06ObjectiveCUserContext
  fi
fi
export TOPICS_TEST_ORIGIN=${TOPICS_TEST_ORIGIN:-http://127.0.0.1:4370}
export TOPICS_TEST_SHOWCASE=${TOPICS_TEST_SHOWCASE:-0}
export TOPICS_TEST_SUPPORT=${TOPICS_TEST_SUPPORT:-0}
work=${TOPICS_IOS_TEST_DIRECTORY:-$(mktemp -d "${TMPDIR:-/tmp}/topics-ios.XXXXXX")}
mkdir -p "$work"
work="$(cd "$work" && pwd)"
cd "$(dirname "$0")"

if ! xcodebuild build-for-testing -project TopicsChatDemos.xcodeproj -scheme TopicsChatDemoTests \
    -destination "platform=iOS Simulator,id=$simulator" -derivedDataPath "$work/derived-data" \
    SYMROOT="$work/products" OBJROOT="$work/intermediates" > "$work/build.log" 2>&1; then
  tail -80 "$work/build.log"
  exit 1
fi

runfile="$(python3 - "$work" <<'PY'
import json
import os
import pathlib
import plistlib
import sys

work = pathlib.Path(sys.argv[1])
candidates = list((work / 'products').glob('TopicsChatDemoTests_*.xctestrun'))
if len(candidates) != 1:
    raise SystemExit('Expected one XCTest run file.')
source = candidates[0]
settings = plistlib.loads(source.read_bytes())
if 'TestConfigurations' in settings:
    targets = [target for config in settings['TestConfigurations'] for target in config['TestTargets']]
else:
    targets = [target for target in settings.values() if 'TestBundlePath' in target]
fixture_path = os.environ['TOPICS_TEST_WORKSPACE_FIXTURE']
if fixture_path:
    fixture = json.loads(pathlib.Path(fixture_path).read_text())
    test_env = {
        'TOPICS_TEST_WORKSPACE_HERO': '1', 'TOPICS_TEST_WORKSPACE_IDENTITY': fixture['identity'],
        'TOPICS_TEST_WORKSPACE_INTEGRATION': os.environ['TOPICS_TEST_WORKSPACE_INTEGRATION'],
        'TOPICS_TEST_PRODUCT_RATING_AUTOMATIC': os.environ['TOPICS_TEST_PRODUCT_RATING_AUTOMATIC'],
        'TOPICS_TEST_APP_KEY': fixture['appKey'], 'TOPICS_TEST_ORIGIN': fixture['origin'],
    }
    if os.environ['TOPICS_TEST_WORKSPACE_INTEGRATION'] == '1':
        test_env.update({
            'TOPICS_TEST_SHOP_APP_KEY': fixture['shop']['appKey'],
            'TOPICS_TEST_SHOP_INTEGRATION_IDENTITY': fixture['shop']['integrationIdentity'],
        })
    if os.environ['TOPICS_TEST_SHOP_HERO'] == '1':
        test_env.update({
            'TOPICS_TEST_SHOP_HERO': '1', 'TOPICS_TEST_SHOP_APP_KEY': fixture['shop']['appKey'],
            'TOPICS_TEST_SHOP_IDENTITY': fixture['shop']['identity'],
            'TOPICS_TEST_SHOP_SCENE': os.environ['TOPICS_TEST_SHOP_SCENE'],
        })
else:
    names = ('TOPICS_TEST_APP_KEY', 'TOPICS_TEST_ORIGIN', 'TOPICS_TEST_SHOWCASE', 'TOPICS_TEST_SUPPORT', 'TOPICS_TEST_USER_CONTEXT')
    test_env = {name: os.environ[name] for name in names}
for target in targets:
    env = target.setdefault('EnvironmentVariables', {})
    env.update(test_env)
    for name in ('TOPICS_TEST_CONVERSATION_ID', 'TOPICS_TEST_SWIFT_IDENTITY', 'TOPICS_TEST_OBJC_IDENTITY', 'TOPICS_TEST_PRODUCT_RATING_CAPTURE'):
        if os.environ.get(name):
            env[name] = os.environ[name]
output = source.with_name('TopicsChat-local.xctestrun')
output.write_bytes(plistlib.dumps(settings))
output.chmod(0o600)
print(output)
PY
)"

xcrun simctl bootstatus "$simulator" -b
xcrun simctl install "$simulator" "$work/products/Debug-iphonesimulator/ObjCDemo.app"
result="$work/TopicsChat-$(date +%Y%m%d-%H%M%S).xcresult"
echo "Result bundle: $result"
xcodebuild test-without-building -xctestrun "$runfile" -destination "platform=iOS Simulator,id=$simulator" \
  -parallel-testing-enabled NO -resultBundlePath "$result" "$@"
