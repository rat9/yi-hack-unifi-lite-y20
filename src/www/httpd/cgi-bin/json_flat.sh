#!/bin/sh

# unifi-lite: reads the settings the web page posts, without jq. On the y20
# every jq start takes about 17 seconds, so a save took over half a minute.

# json_flat JSON
# Prints KEY=VALUE for each entry of a flat JSON object. Returns 1 and prints
# nothing if the text is anything else (nested values, broken JSON, odd keys).
json_flat()
{
    printf '%s\n' "$1" | awk '
    function skip() { while (substr(s, p, 1) ~ /^[ \t\r\n]$/) p++ }
    function str(   o, c) {
        if (substr(s, p, 1) != "\"") { bad = 1; return "" }
        p++; o = ""
        while (p <= n) {
            c = substr(s, p, 1); p++
            if (c == "\"") return o
            if (c == "\\") {
                c = substr(s, p, 1); p++
                if (c == "n" || c == "t") c = "\t"
                else if (c != "\"" && c != "\\" && c != "/") { bad = 1; return "" }
            }
            o = o c
        }
        bad = 1; return ""
    }
    function value(   m) {
        if (substr(s, p, 1) == "\"") return str()
        m = ""
        while (substr(s, p, 1) ~ /^[a-z0-9.+-]$/) { m = m substr(s, p, 1); p++ }
        if (m != "true" && m != "false" && m != "null" && m !~ /^-?[0-9]+(\.[0-9]+)?$/) bad = 1
        return m
    }
    { s = s (NR > 1 ? "\n" : "") $0 }
    END {
        n = length(s); p = 1; skip()
        if (substr(s, p, 1) != "{") exit 1
        p++; skip(); rows = ""
        if (substr(s, p, 1) == "}") p++
        else while (1) {
            skip(); k = str(); if (bad || k !~ /^[A-Za-z0-9_]+$/) exit 1
            skip(); if (substr(s, p, 1) != ":") exit 1
            p++; skip(); v = value(); if (bad) exit 1
            rows = rows k "=" v "\n"
            skip(); c = substr(s, p, 1); p++
            if (c == "}") break
            if (c != ",") exit 1
        }
        skip(); if (p <= n) exit 1
        printf "%s", rows
    }'
}
