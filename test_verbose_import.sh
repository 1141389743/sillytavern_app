#!/bin/bash
# Verbose test of import
rm -f /tmp/test_v.jar

echo "=== 1. Get CSRF ==="
RESP=$(curl -s -c /tmp/test_v.jar http://localhost:8000/csrf-token)
TOKEN=$(echo "$RESP" | python3 -c "import sys,json;print(json.load(sys.stdin)['token'])")
echo "Token: $TOKEN"

echo ""
echo "=== 2. Login with this token ==="
LOGIN=$(curl -v -c /tmp/test_v.jar -b /tmp/test_v.jar -X POST http://localhost:8000/api/users/login \
  -H "Content-Type: application/json" \
  -H "X-CSRF-Token: $TOKEN" \
  -d '{"handle":"admin","password":"admin"}' 2>&1)
echo "$LOGIN" | grep -E "^[<>]|HTTP|Set-Cookie|X-CSRF|401|403|200|201"
echo "Body: $(echo "$LOGIN" | tail -1)"

echo ""
echo "=== 3. Try import with same token ==="
# Build a test PNG
python3 -c "
import struct, zlib, json
chara = json.dumps({'name':'VerboseTest','description':'Test'}).encode('utf-8')
png = b'\x89PNG\r\n\x1a\n'
crc = lambda t,d: struct.pack('>I', zlib.crc32(t+d)&0xffffffff)
mk = lambda t,d: struct.pack('>I',len(d)) + t + d + crc(t,d)
ihdr = struct.pack('>IIBBBBB',1,1,8,2,0,0,0)
png += mk(b'IHDR', ihdr) + mk(b'tEXt', b'chara\x00'+chara)
png += mk(b'IDAT', zlib.compress(b'\x00\xff')) + mk(b'IEND', b'')
open('/tmp/vtest.png','wb').write(png)
"
IMPORT=$(curl -v -b /tmp/test_v.jar -X POST http://localhost:8000/api/characters/import \
  -H "X-CSRF-Token: $TOKEN" \
  -F "avatar=@/tmp/vtest.png;type=image/png" \
  -F "file_type=png" 2>&1)
echo "$IMPORT" | grep -E "^[<>]|HTTP|Set-Cookie|X-CSRF|401|403|200|201"
echo "Body: $(echo "$IMPORT" | tail -1)"

echo ""
echo "=== 4. Get fresh CSRF then import ==="
TOKEN2=$(curl -s -c /tmp/test_v.jar http://localhost:8000/csrf-token | python3 -c "import sys,json;print(json.load(sys.stdin)['token'])")
echo "New token: $TOKEN2"
IMPORT2=$(curl -v -b /tmp/test_v.jar -X POST http://localhost:8000/api/characters/import \
  -H "X-CSRF-Token: $TOKEN2" \
  -F "avatar=@/tmp/vtest.png;type=image/png" \
  -F "file_type=png" 2>&1)
echo "$IMPORT2" | grep -E "^[<>]|HTTP|Set-Cookie|X-CSRF|401|403|200|201"
echo "Body: $(echo "$IMPORT2" | tail -1)"

echo ""
echo "=== Done ==="
