# 裝、更新、停掉 Kunigo：在放 Kunigo 的資料夾執行，做哪一件看後面寫什麼；停在一半的，再執行一次同一行就接著做完
# sudo sh linux.sh：建好資料庫、寫好設定檔、打開三支程式，之後電腦開機自己開；已經做好的不動
# sudo sh linux.sh Kunigo-<版本>.tar.gz：換成那一版；用 Docker 跑的也是這一行
# sudo sh linux.sh off：三支都停掉，開機也不再開
set -eu

fail() {
    printf '\n%s\n' "$1"
    exit 1
}

# 做之前要有的：缺一樣就什麼都不動
ready() {
    dotnet=$(command -v dotnet) && "$dotnet" --list-runtimes | grep -q '^Microsoft.AspNetCore.App 10\.' || fail "找不到 ASP.NET Core Runtime 10：照 README 裝好，再執行一次：$again"
    command -v psql >/dev/null || fail "找不到 Postgres：照 README 裝好，再執行一次：$again"
    [ "$owner" != root ] || fail "這個資料夾是 root 的，網站不用 root 跑。把它交給一個一般帳號，再執行一次：sudo chown -R <帳號> '$root'"
}

close() {
    if [ -n "$docker" ]; then
        (cd "$root" && docker compose down) || fail "停不下來，原因寫在上面。改好之後再執行一次：$again"
        return
    fi
    for one in kunigo kunigo-mailjob kunigo-edgejob; do
        systemctl disable --now "$one" >/dev/null 2>&1 || true
        rm -f "/etc/systemd/system/$one.service"
    done
    systemctl daemon-reload
}

# 資料庫：$1 是那一版所在的資料夾；用這台電腦的 postgres 帳號連進去，Postgres 在別台的照 PGHOST 連、打密碼
databases() {
    work=$(mktemp -d)
    trap 'rm -rf "$work"' EXIT
    lost=
    cp -r "$1/database" "$work/"
    for name in Kunigo Kunigo.MailJob Kunigo.EdgeJob; do
        mkdir -p "$work/settings/$name"
        [ -s "$root/settings/$name/settings.json" ] || lost=yes
    done
    chown -R postgres "$work" 2>/dev/null || true
    as='runuser -u postgres --'
    [ -z "${PGHOST-}" ] || as=
    (cd "$work" && $as psql -U postgres -v "lost=${lost:-no}" -f database/Postgres/init.sql -f database/Postgres/update.sql) || fail "原因寫在上面，改好之後再執行一次：$again$back"
    for name in Kunigo Kunigo.MailJob Kunigo.EdgeJob; do
        [ ! -s "$work/settings/$name/settings.json" ] || install -D -o "$owner" -m 600 "$work/settings/$name/settings.json" "$root/settings/$name/settings.json"
    done
}

# 換上新版：設定檔、資料、自己放進來的檔都留著
replace() {
    for one in "$here"/*; do
        name=$(basename "$one")
        chown -R "$owner" "$one"
        if [ "$name" = settings ]; then
            cp -r "$one/." "$root/settings/"
            continue
        fi
        [ ! -d "$root/$name" ] || rm -rf "${root:?}/$name"
        mv -f "$one" "$root/$name"
    done
    rm -rf "$here"
}

unit() {
    # systemd 把 % 當成代號，資料夾名稱裡有的寫成 %%
    place=$(printf '%s' "$root" | sed 's/%/%%/g')
    cat > "/etc/systemd/system/$1.service" <<UNIT
[Unit]
Description=Kunigo $3
Wants=network-online.target
After=network-online.target postgresql.service
StartLimitIntervalSec=0

[Service]
User=$owner
WorkingDirectory=$place
ExecStart="$dotnet" "$place/bin/$2/$2.dll"
Restart=always
RestartSec=5
NoNewPrivileges=true
PrivateTmp=true
ProtectSystem=full

[Install]
WantedBy=multi-user.target
UNIT
}

# 設定檔裡的一格：$1 是名稱，$2 是第幾個
setting() {
    sed -n "s/.*\"$1\": *\"\{0,1\}\([^\",]*\).*/\1/p" "$root/settings/Kunigo/settings.json" | sed -n "$2p"
}

open() {
    if [ -n "$docker" ]; then
        (cd "$root" && docker compose up -d) || {
            (cd "$root" && docker compose logs setup)
            fail "沒有打開，原因寫在上面。改好之後再執行一次：$again"
        }
        printf '\nKunigo 開好了。\n'
        return
    fi
    unit kunigo Kunigo 站台
    unit kunigo-mailjob Kunigo.MailJob 寄信
    unit kunigo-edgejob Kunigo.EdgeJob 資安
    systemctl daemon-reload
    systemctl enable --now kunigo kunigo-mailjob kunigo-edgejob 2>/dev/null || true
    # 開不起來的十秒內就會停掉、重開
    sleep 10
    shut=
    for one in kunigo:站台 kunigo-mailjob:寄信 kunigo-edgejob:資安; do
        [ "$(systemctl show -p ActiveState -p NRestarts --value "${one%%:*}" | sort | tr '\n' ' ')" = '0 active ' ] && continue
        shut=yes
        printf '\n%s沒有開起來：\n' "${one##*:}"
        journalctl -o cat -n 6 "_SYSTEMD_UNIT=${one%%:*}.service"
    done
    [ -z "$shut" ] || fail "照上面寫的原因改好，再執行一次：$again"

    printf '\nKunigo 開好了，之後電腦開機自己開。\n'
    code=$(PGPASSWORD=$(setting Password 1) psql -h "$(setting Host 1)" -p "$(setting Port 1)" -U kunigo -d shared -Atc "SELECT v.code FROM access_key.vw_access_key AS v WHERE v.type = 'start' AND v.active")
    port=$(setting Port 2)
    if [ -z "$code" ]; then
        printf 'http://localhost:%s\n' "$port"
    else
        printf '第一次使用，用下面其中一個網址打開，建立公司和第一位管理員：\n在這台電腦上：http://localhost:%s/start?code=%s\n接好網域的：https://<你的網域>/start?code=%s\n' "$port" "$code" "$code"
    fi
}

main() {
    here=$(cd "$(dirname "$0")" && pwd)
    root=$here
    back=
    again="sudo sh linux.sh${1:+ $1}"
    [ "$(id -u)" = 0 ] || fail "前面要加 sudo：$again"

    # 從新版自己的這個檔接著做：換的步驟照新版的
    if [ "${1-}" = new ]; then
        root=$(dirname "$here")
        again="sudo sh linux.sh $2"
        back="
想先用原本的那一版，執行：sudo sh linux.sh"
    fi
    owner=$(stat -c %U "$root")
    docker=
    [ ! -d "$root/run/Postgres" ] || docker=yes

    case ${1-} in
        '')
            [ -n "$docker" ] || ready
            [ -n "$docker" ] || { close; databases "$root"; }
            open
            ;;
        off)
            close
            printf '三支程式都停掉了，開機也不會自己開。\n'
            ;;
        new)
            [ -n "$docker" ] || ready
            close
            [ -n "$docker" ] || databases "$here"
            replace
            open
            ;;
        *.tar.gz)
            [ -f "$1" ] || fail "這裡沒有 $1：把下載的檔放進這個資料夾，再執行一次：$again"
            rm -rf "$root/new"
            mkdir "$root/new"
            tar -xzf "$1" -C "$root/new" --strip-components 1 --no-same-owner && [ -s "$root/new/linux.sh" ] || {
                rm -rf "$root/new"
                fail "$1 解不開，什麼都沒有動。重新下載，再執行一次：$again"
            }
            exec sh "$root/new/linux.sh" new "$1"
            ;;
        *)
            fail '後面不寫、寫 off，或寫新版的檔名（例：Kunigo-0.2.0.tar.gz）'
            ;;
    esac
}

main "$@"
