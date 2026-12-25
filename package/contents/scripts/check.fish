#!/usr/bin/env fish
# Read-only check. Usage: check.fish quick|repo|aur
#   quick  compares with the lists from the last check, no network
#   repo   downloads fresh repository lists
#   aur    asks the AUR
# Prints tab-separated lines: REPO|AUR name old new,  SIZE bytes,  HELPER name,  ERR text,  DONE
set -gx LC_ALL C
set -g cache $HOME/.cache
set -q XDG_CACHE_HOME; and test -n "$XDG_CACHE_HOME"; and set cache $XDG_CACHE_HOME
# Own database copy, so the real pacman database and other checkers are not touched
set -gx CHECKUPDATES_DB $cache/updateglance/db

function emit -a kind
    for line in $argv[2..]
        string match -q '*[ignored]*' -- $line; and continue
        set -l m (string match -r '^(\S+)\s+(\S+)\s+->\s+(\S+)' -- $line)
        and printf '%s\t%s\t%s\t%s\n' $kind $m[2] $m[3] $m[4]
    end
end

function emit_size
    set -l sizes (pacman -Sup --noconfirm --dbpath $CHECKUPDATES_DB --print-format %s 2>/dev/null | string match -r '^\d+$')
    test (count $sizes) -gt 0
    and printf 'SIZE\t%s\n' (math -s0 (string join + -- $sizes))
end

switch "$argv[1]"
    case quick
        # Nothing saved yet: end without DONE, the result is then ignored
        test -d $CHECKUPDATES_DB/sync -a -e $CHECKUPDATES_DB/local; or exit
        set -l repo (pacman -Qu --color never --dbpath $CHECKUPDATES_DB 2>/dev/null)
        emit REPO $repo
        test (count $repo) -gt 0; and emit_size
    case repo
        if not type -q checkupdates
            printf 'ERR\tcheckupdates is missing. Install pacman-contrib.\n'
        else
            mkdir -p $CHECKUPDATES_DB
            set -l repo (checkupdates --nocolor 2>/dev/null)
            switch $status
                case 0
                    emit REPO $repo
                    emit_size
                case 2
                    # no updates
                case '*'
                    printf 'ERR\tCould not reach the repositories.\n'
            end
        end
    case aur
        set -l helper
        for h in paru yay
            type -q $h; and set helper $h; and break
        end
        if test -n "$helper"
            set -l errfile (mktemp)
            set -l aur (timeout 90 $helper -Qua 2>$errfile | string replace -ra '\e\[[0-9;]*m' '')
            set -l aurcode $pipestatus[1]
            emit AUR $aur
            # "no updates" also exits 1, but without any error text
            if test $aurcode -ne 0; and test (count $aur) -eq 0; and test -s $errfile
                printf 'ERR\tCould not check the AUR.\n'
            end
            rm -f $errfile
            printf 'HELPER\t%s\n' $helper
        end
end
echo DONE
