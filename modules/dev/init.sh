#!/usr/bin/env bash
rustup default stable || true
python3.13 -m pip config set global.index-url https://mirrors.tuna.tsinghua.edu.cn/pypi/web/simple || true
go env -w GOPROXY=https://goproxy.io,direct || true
