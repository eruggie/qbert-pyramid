#!/usr/bin/env bash
# Build a portable Q*BERTESCHE distribution for Windows x64.
set -euo pipefail
source "$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd -P)/common.sh"
[[ $# -eq 0 ]] || ap_fail 'Uso: bash tools/build_windows.sh'
ap_require_commands bash python3 git zip unzip timeout sha256sum mktemp realpath cp mv mkdir ln
bash "$AP_ROOT/tools/doctor.sh"
bash "$AP_ROOT/tools/test.sh"
ap_select_engine
ap_timeout 180
ap_prepare_state escher-build
mkdir -p -- "$AP_STATE/data/godot/export_templates"
ln -s -- "$AP_TEMPLATES" "$AP_STATE/data/godot/export_templates/$AP_TEMPLATE_VERSION"
package="$AP_STATE/package"
mkdir -p -- "$package/docs/qbertesche"
for relative_path in LICENSE THIRD_PARTY_NOTICES.txt docs/INSTALL_WINDOWS.md docs/LICENSING.md docs/PLAYER_GUIDE.md docs/ASSET_LICENSES.md docs/THIRD_PARTY_NOTICES.txt docs/qbertesche/RELEASE_NOTES_2.0.md docs/qbertesche/WINDOWS_TEST.md docs/qbertesche/ART_ASSET_REGISTER.md; do
	mkdir -p -- "$package/$(dirname -- "$relative_path")"
	cp -- "$AP_ROOT/$relative_path" "$package/$relative_path"
done
cp -- "$AP_ROOT/docs/qbertesche/START_WINDOWS.txt" "$package/README.txt"
cat > "$package/SOURCE_NOTICE.txt" <<'NOTICE'
Q*BERTESCHE / QBERT Pyramid Rel 2.0
GPL-3.0-only. See LICENSE and docs/LICENSING.md for details.

The corresponding source archive is QBertPyramid-source.zip.
BUILD_INFO.json identifies the revision in git.commit. When git.dirty is true,
the working tree contained local changes at build time. SOURCE_FILES.sha256
lists the files and checksums for the exact source snapshot.
NOTICE
revision="$(python3 "$AP_ROOT/tools/verify_results.py" build-info "$AP_ROOT" "$package" "$AP_TOOLCHAIN" "$AP_GODOT" "$AP_TEMPLATES" "$AP_VERSION")"
release_version="$(python3 -c 'import json,sys; print(json.load(open(sys.argv[1]))["project_version"])' "$AP_TOOLCHAIN")"
artifact="QBERTESCHE_${release_version}_Windows_x64-${revision}-$(date -u +%Y%m%dT%H%M%SZ)-${AP_STATE##*.}"
ap_run_logged 'Export Windows release x86_64' "$AP_STATE/export.log" \
	"$AP_GODOT" --headless --path "$AP_ROOT" --log-file "$AP_STATE/export-engine.log" \
	--export-release 'Windows Desktop' "$package/QBERTESCHE.exe"
ap_check_logs "$AP_STATE/export-engine.log"
[[ -s "$package/QBERTESCHE.exe" && -s "$package/QBERTESCHE.pck" ]] || ap_fail 'Export incompleto.'
for scene in main_menu rules_lab game_screen escher_test_hub; do
	ap_run_logged "PCK isolato: $scene (Linux headless)" "$AP_STATE/pck-$scene.log" \
		"$AP_GODOT" --headless --audio-driver Dummy --path "$AP_STATE" \
		--main-pack "$package/QBERTESCHE.pck" --scene "res://scenes/$scene.tscn" \
		--quit-after 10 --log-file "$AP_STATE/pck-$scene-engine.log"
	ap_check_logs "$AP_STATE/pck-$scene-engine.log"
done
ap_run_logged 'Risorse PCK isolate' "$AP_STATE/pck-resources.log" \
	"$AP_GODOT" --headless --audio-driver Dummy --path "$AP_STATE" \
	--main-pack "$package/QBERTESCHE.pck" --script "$AP_ROOT/tests/pck_resources_smoke.gd"
python3 "$AP_ROOT/tools/verify_results.py" source-archive "$AP_ROOT" "$package"
mv -- "$package/QBertPyramid-source.zip" "$AP_STATE/QBertPyramid-source.zip"
python3 "$AP_ROOT/tools/verify_results.py" checksums "$package"
archive="$AP_STATE/$artifact.zip"
(cd -- "$package" && zip -q -r -X "$archive" .)
unzip -t "$archive" > "$AP_STATE/zip-check.log"
python3 "$AP_ROOT/tools/verify_results.py" zip "$archive"
python3 "$AP_ROOT/tools/verify_results.py" source-check "$AP_ROOT" "$package"
mkdir -p -- "$AP_ROOT/builds"
delivery="$AP_ROOT/builds/$artifact"
[[ ! -e "$delivery" ]] || ap_fail 'Destinazione già presente.'
mkdir -- "$delivery"
mv -- "$package" "$delivery/runtime"
mv -- "$AP_STATE/QBertPyramid-source.zip" "$delivery/QBertPyramid-source.zip"
mv -- "$archive" "$delivery/$artifact.zip"
(cd -- "$delivery" && sha256sum -- "$artifact.zip" QBertPyramid-source.zip > SHA256SUMS.txt)
printf 'Distribuzione locale: %s\nLog: %s\n' "$delivery" "$AP_STATE"
