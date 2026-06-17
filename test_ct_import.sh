#!/bin/bash
# Test import with proper Content-Type (just the multipart, not application/json)
COOKIE_JAR=/tmp/st_cookies3.txt
rm -f $COOKIE_JAR

echo "=== Step 1: Login ==="
CSRF=$(curl -s -c $COOKIE_JAR http://localhost:8000/csrf-token | python3 -c "import sys,json;print(json.load(sys.stdin)['token'])")
echo "CSRF: $CSRF"
curl -s -c $COOKIE_JAR -b $COOKIE_JAR -X POST http://localhost:8000/api/users/login \
  -H "Content-Type: application/json" -H "X-CSRF-Token: $CSRF" \
  -d '{"handle":"admin","password":"admin"}' > /dev/null
echo "Logged in"

# Step 2: Test without extra Content-Type header (correct behavior)
echo ""
echo "=== Step 2: Import with ONLY X-CSRF-Token (no Content-Type overridden) ==="
python3 -c "
import struct, zlib, json
chara = json.dumps({'name':'TestDirect','description':'Direct multipart test'}).encode('utf-8')
png = b'\x89PNG\r\n\x1a\n'
ihdr = struct.pack('>IIBBBBB',1,1,8,2,0,0,0)
crc = lambda t,d: struct.pack('>I', zlib.crc32(t+d)&0xffffffff)
mk = lambda t,d: struct.pack('>I',len(d)) + t + d + crc(t,d)
png += mk(b'IHDR', ihdr)
png += mk(b'tEXt', b'chara\x00'+chara)
png += mk(b'IDAT', zlib.compress(b'\x00\xff'))
png += mk(b'IEND', b'')
open('/tmp/test_png_direct.png','wb').write(png)
"
RESULT=$(curl -s -b $COOKIE_JAR -X POST http://localhost:8000/api/characters/import \
  -H "X-CSRF-Token: $CSRF" \
  -F "avatar=@/tmp/test_png_direct.png;type=image/png" \
  -F "file_type=png")
echo "Result: $RESULT"

# Step 3: Test with Content-Type: application/json OVERRIDDEN (what our app does)
echo ""
echo "=== Step 3: Test WITH Content-Type: application/json (bad behavior) ==="
python3 -c "
import struct, zlib, json
chara = json.dumps({'name':'TestBadCT','description':'Bad CT test'}).encode('utf-8')
png = b'\x89PNG\r\n\x1a\n'
ihdr = struct.pack('>IIBBBBB',1,1,8,2,0,0,0)
crc = lambda t,d: struct.pack('>I', zlib.crc32(t+d)&0xffffffff)
mk = lambda t,d: struct.pack('>I',len(d)) + t + d + crc(t,d)
png += mk(b'IHDR', ihdr)
png += mk(b'tEXt', b'chara\x00'+chara)
png += mk(b'IDAT', zlib.compress(b'\x00\xff'))
png += mk(b'IEND', b'')
open('/tmp/test_png_badct.png','wb').write(png)
"
# First get a new CSRF (might need refreshed session)
CSRF=$(curl -s -c $COOKIE_JAR http://localhost:8000/csrf-token | python3 -c "import sys,json;print(json.load(sys.stdin)['token'])")
RESULT=$(curl -s -b $COOKIE_JAR -X POST http://localhost:8000/api/characters/import \
  -H "Content-Type: application/json" \
  -H "X-CSRF-Token: $CSRF" \
  -F "avatar=@/tmp/test_png_badct.png;type=image/png" \
  -F "file_type=png")
echo "Result: $RESULT"

# Step 4: What about JSON import with Content-Type: application/json?
echo ""
echo "=== Step 4: JSON file import test ==="
echo '{"name":"JSONTest","description":"JSON import test"}' > /tmp/test_char.json
CSRF=$(curl -s -c $COOKIE_JAR http://localhost:8000/csrf-token | python3 -c "import sys,json;print(json.load(sys.stdin)['token'])")
RESULT=$(curl -s -b $COOKIE_JAR -X POST http://localhost:8000/api/characters/import \
  -H "Content-Type: application/json" \
  -H "X-CSRF-Token: $CSRF" \
  -F "avatar=@/tmp/test_char.json;type=application/json" \
  -F "file_type=json")
echo "Result: $RESULT"

# Step 5: List all characters
echo ""
echo "=== Step 5: Verify ==="
CSRF=$(curl -s -c $COOKIE_JAR http://localhost:8000/csrf-token | python3 -c "import sys,json;print(json.load(sys.stdin)['token'])")
curl -s -b $COOKIE_JAR -X POST http://localhost:8000/api/characters/all \
  -H "Content-Type: application/json" -H "X-CSRF-Token: $CSRF" -d '{}' | python3 -c "
import sys,json
data = json.load(sys.stdin)
if isinstance(data,list):
    for c in data: print('  ' + str({k:c[k] for k in ['name','avatar']}))
else:
    print(data)
" 2>/dev/null

echo ""
echo "=== Done ==="
