#!/bin/sh
# Сервер на вашем Mac (Godot должен лежать в Программах, проект хоть раз открыт в редакторе)
cd "$(dirname "$0")"
/Applications/Godot.app/Contents/MacOS/Godot --headless --path ../godot -- --server --port=8910
