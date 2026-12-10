# Copyright (c) 2010, Huy Nguyen, http://www.huyng.com
# All rights reserved.
# 
# Redistribution and use in source and binary forms, with or without modification, are permitted provided 
# that the following conditions are met:
# 
#     * Redistributions of source code must retain the above copyright notice, this list of conditions 
#       and the following disclaimer.
#     * Redistributions in binary form must reproduce the above copyright notice, this list of conditions and the
#       following disclaimer in the documentation and/or other materials provided with the distribution.
#     * Neither the name of Huy Nguyen nor the names of contributors
#       may be used to endorse or promote products derived from this software without 
#       specific prior written permission.
#       
# THIS SOFTWARE IS PROVIDED BY THE COPYRIGHT HOLDERS AND CONTRIBUTORS "AS IS" AND ANY EXPRESS OR IMPLIED 
# WARRANTIES, INCLUDING, BUT NOT LIMITED TO, THE IMPLIED WARRANTIES OF MERCHANTABILITY AND FITNESS FOR A
# PARTICULAR PURPOSE ARE DISCLAIMED. IN NO EVENT SHALL THE COPYRIGHT HOLDER OR CONTRIBUTORS BE LIABLE FOR 
# ANY DIRECT, INDIRECT, INCIDENTAL, SPECIAL, EXEMPLARY, OR CONSEQUENTIAL DAMAGES (INCLUDING, BUT NOT LIMITED
# TO, PROCUREMENT OF SUBSTITUTE GOODS OR SERVICES; LOSS OF USE, DATA, OR PROFITS; OR BUSINESS INTERRUPTION) 
# HOWEVER CAUSED AND ON ANY THEORY OF LIABILITY, WHETHER IN CONTRACT, STRICT LIABILITY, OR TORT (INCLUDING 
# NEGLIGENCE OR OTHERWISE) ARISING IN ANY WAY OUT OF THE USE OF THIS SOFTWARE, EVEN IF ADVISED OF THE 
# POSSIBILITY OF SUCH DAMAGE.


# USAGE:
# s bookmarkname - saves the curr dir as bookmarkname
# g bookmarkname - jumps to that bookmark
# g b[TAB]       - tab completion is available
# p bookmarkname - prints the bookmark
# p b[TAB]       - tab completion is available
# d bookmarkname - deletes the bookmark
# d [TAB]        - tab completion is available
# l              - list all bookmarks

# Modified to support dashes in marks -> move from env vars to grep

# setup file to store bookmarks
SDIRS="${SDIRS:-$HOME/.sdirs}"
touch "$SDIRS"

RED="0;31m"

# print a warning in red
_warn() {
    printf '\033[%sWARNING: %s\033[00m\n' "$RED" "$1"
}

# expand a leading literal $HOME stored in the bookmarks file (no eval)
_expand_home() {
    local p=$1
    case "$p" in
        '$HOME'|'$HOME'/*) p="$HOME${p#\$HOME}" ;;
    esac
    printf '%s' "$p"
}

# print the raw stored path for an exact bookmark name (empty if missing)
_lookup() {
    awk -F= -v n="$1" '$1 == n { sub(/^[^=]*=/, ""); print; exit }' "$SDIRS"
}

# validate bookmark name (alphanumerics, underscores, dashes)
_bookmark_name_valid() {
    if [ -z "$1" ]; then
        echo "bookmark name required"
        return 1
    elif [ "$1" != "$(printf '%s' "$1" | sed 's/[^A-Za-z0-9_-]//g')" ]; then
        echo "bookmark name is not valid (use alphanumeric, underscores, or dashes)"
        return 1
    fi
    return 0
}

# remove all lines for an exact bookmark name
_purge_line() {
    local t
    [ -s "$SDIRS" ] || return 0
    t=$(mktemp) || return 1
    awk -F= -v n="$1" '$1 != n' "$SDIRS" > "$t" && cat "$t" > "$SDIRS"
    rm -f "$t"
}

# print out help; returns 1 when help was shown
check_help() {
    if [ "$1" = "-h" ] || [ "$1" = "-help" ] || [ "$1" = "--help" ]; then
        echo ''
        echo 's <bookmark_name> - Saves the current directory as "bookmark_name"'
        echo 'g <bookmark_name> - Goes (cd) to the directory associated with "bookmark_name"'
        echo 'p <bookmark_name> - Prints the directory associated with "bookmark_name"'
        echo 'd <bookmark_name> - Deletes the bookmark'
        echo 'l                 - Lists all available bookmarks'
        return 1
    fi
    return 0
}

# save current directory to bookmarks
s() {
    check_help "$1" || return
    _bookmark_name_valid "$1" || return
    local curdir=$PWD
    case "$curdir" in
        "$HOME"|"$HOME"/*) curdir="\$HOME${curdir#"$HOME"}" ;;
    esac
    _purge_line "$1"
    printf '%s=%s\n' "$1" "$curdir" >> "$SDIRS"
}

# jump to bookmark
g() {
    check_help "$1" || return
    local target
    target=$(_lookup "$1")
    if [ -z "$target" ]; then
        _warn "'$1' bookmark does not exist"
        return 1
    fi
    target=$(_expand_home "$target")
    if [ -d "$target" ]; then
        cd -- "$target"
    else
        _warn "'$target' does not exist"
        return 1
    fi
}

# print bookmark
p() {
    check_help "$1" || return
    local target
    target=$(_lookup "$1")
    if [ -z "$target" ]; then
        _warn "'$1' bookmark does not exist"
        return 1
    fi
    printf '%s\n' "$(_expand_home "$target")"
}

# delete bookmark
d() {
    check_help "$1" || return
    _bookmark_name_valid "$1" || return
    _purge_line "$1"
}

# list bookmarks
l() {
    check_help "$1" || return
    # if color output is not working, remove the \033 escapes below
    sort "$SDIRS" | awk -F= '{
        printf "\033[0;33m%-20s\033[0m %s\n", $1, substr($0, index($0, "=") + 1)
    }'
}

# list bookmark names only (for completion)
_l() {
    cut -d= -f1 "$SDIRS" | sort
}

# bash completion command
_comp() {
    local curw=${COMP_WORDS[COMP_CWORD]}
    COMPREPLY=( $(compgen -W "$(_l)" -- "$curw") )
    return 0
}

# zsh completion command
_compzsh() {
    reply=( $(_l) )
}

# bind completion
if [ -n "$ZSH_VERSION" ]; then
    compctl -K _compzsh g
    compctl -K _compzsh p
    compctl -K _compzsh d
else
    shopt -s progcomp
    complete -F _comp g
    complete -F _comp p
    complete -F _comp d
fi

