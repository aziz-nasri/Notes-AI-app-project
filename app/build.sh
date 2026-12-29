#!/bin/bash
# Usage: ./build.sh [version]   -> dist/app-<version>.tar.gz
set -euo pipefail
cd "$(dirname "$0")"
VERSION="${1:-v1}"
rm -rf build && mkdir -p build/bin build/frontend dist

# Wheels for Amazon Linux 2023 (Python 3.9, x86_64), whatever your laptop runs.
python3 -m pip install -r requirements.txt --target build/vendor \
  --platform manylinux2014_x86_64 --platform manylinux_2_28_x86_64 \
  --python-version 3.9 --only-binary=:all:

cp app.py build/
cp bin/start.sh build/bin/
if [ -d frontend ]; then cp -r frontend/. build/frontend/; fi
curl -fsSL -o build/rds-ca.pem \
  https://truststore.pki.rds.amazonaws.com/eu-west-1/eu-west-1-bundle.pem

chmod -R a+rX build && chmod 755 build/bin/start.sh
tar -czf "dist/app-$VERSION.tar.gz" -C build .
echo "Built dist/app-$VERSION.tar.gz"