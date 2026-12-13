#!/system/bin/sh
# venice HAL 的完整依赖闭包取件（一次跑完，不需要来回补）
#
#   su -c sh /sdcard/Download/DSH-Go/venice-pull-closure.sh
#
# 做法：用 /system/bin/linker64 --list 让动态链接器自己解析每个 HAL 与每个已取回的库，
# 凡是解析到 /vendor/lib64 或 /odm/lib64 的文件都复制进 art-abi/lib64，重复到不再增长。
# /system/lib64 的库由 AOSP recovery 提供，不复制。
set -u
BASE=/sdcard/Download/DSH-Go/venice-hal/vendor/art-abi
BINS=$BASE/bin
LIBS=$BASE/lib64
mkdir -p "$LIBS" || exit 1

LP=$LIBS:/vendor/lib64:/odm/lib64:/system/lib64
round=0
while [ "$round" -lt 5 ]; do
    round=$((round + 1))
    before=$(ls "$LIBS" | wc -l)
    for f in "$BINS"/* "$LIBS"/*; do
        [ -f "$f" ] || continue
        LD_LIBRARY_PATH=$LP /system/bin/linker64 --list "$f" 2>/dev/null |
        while read -r line; do
            case "$line" in
                /vendor/lib64/*|/odm/lib64/*)
                    lib=${line##*/}
                    if [ ! -f "$LIBS/$lib" ] && [ -f "$line" ]; then
                        cp -f "$line" "$LIBS/$lib" && echo "  + $lib"
                    fi
                    ;;
            esac
        done
    done
    after=$(ls "$LIBS" | wc -l)
    echo "第 $round 轮：$before -> $after"
    [ "$after" -eq "$before" ] && break
done

echo
echo "库总数: $(ls "$LIBS" | wc -l)"
echo "HAL 数:  $(ls "$BINS" | wc -l)"
du -sh "$BASE" 2>/dev/null
