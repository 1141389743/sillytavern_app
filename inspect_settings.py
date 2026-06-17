#!/bin/sh
# Inspect SillyTavern settings.json for API backend configurations
awk '
/^    "main_api"/ {
    print NR": " $0
    for(i=1; i<=3 && getline nxt > 0; i++) print (NR+i)": " nxt
    print "---"
}
/^    "oai_settings"/ {
    print NR": " $0
    for(i=1; i<=15 && getline nxt > 0; i++) print (NR+i)": " nxt
    print "---"
}
/^    "claude_settings"/ {
    print NR": " $0
    for(i=1; i<=10 && getline nxt > 0; i++) print (NR+i)": " nxt
    print "---"
}
/^    "kobold_settings"/ {
    print NR": " $0
    for(i=1; i<=10 && getline nxt > 0; i++) print (NR+i)": " nxt
    print "---"
}
/^    "windowai_settings"/ {
    print NR": " $0
    for(i=1; i<=10 && getline nxt > 0; i++) print (NR+i)": " nxt
    print "---"
}
' /home/node/app/data/default-user/settings.json
