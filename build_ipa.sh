#!/bin/bash
# ============================================================
# 在 Mac 上构建免签名 ipa（供 TrollStore 安装）
# 用法：把整个 html 文件夹拷到 Mac，终端里执行：
#   chmod +x build_ipa.sh
#   ./build_ipa.sh
# 产物：HTMLRunner.ipa（同级目录）
# ============================================================
set -e
cd "$(dirname "$0")"

echo "==> [1/3] 构建（不签名）..."
xcodebuild \
  -project HTMLRunner.xcodeproj \
  -scheme HTMLRunner \
  -configuration Release \
  -sdk iphoneos \
  -derivedDataPath build \
  CODE_SIGNING_ALLOWED=NO \
  CODE_SIGNING_REQUIRED=NO \
  build

APP_PATH="build/Build/Products/Release-iphoneos/HTMLRunner.app"
if [ ! -d "$APP_PATH" ]; then
  echo "!! 未找到构建产物：$APP_PATH"
  exit 1
fi

echo "==> [2/3] 打包 IPA ..."
rm -rf Payload HTMLRunner.ipa
mkdir -p Payload
cp -r "$APP_PATH" Payload/
zip -r -q HTMLRunner.ipa Payload
rm -rf Payload

echo "==> [3/3] 完成：$(pwd)/HTMLRunner.ipa"
echo "把 HTMLRunner.ipa 用 TrollStore 安装即可。"
