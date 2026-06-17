#!/bin/sh
grep -rn "requireLogin\|csrf\|multer\|app\.use\|setupPrivateEnd\|securityOverride\|cookieParser\|session\|bodyParser" /home/node/app/src/ 2>/dev/null | head -80
