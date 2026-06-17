#!/bin/bash
# Test full SillyTavern import flow
COOKIE_JAR=/tmp/st_cookies2.txt
rm -f $COOKIE_JAR

# Step 1: Get CSRF and session
echo "=== 1. CSRF + Session ==="
CSRF_OUT=$(curl -s -c $COOKIE_JAR http://localhost:8000/csrf-token)
CSRF=$(echo "$CSRF_OUT" | python3 -c "import sys,json; print(json.load(sys.stdin)['token'])" 2>/dev/null)
echo "CSRF: $CSRF"

# Step 2: Login as admin
echo ""
echo "=== 2. Login ==="
LOGIN=$(curl -s -c $COOKIE_JAR -b $COOKIE_JAR -X POST http://localhost:8000/api/users/login \
  -H "Content-Type: application/json" \
  -H "X-CSRF-Token: $CSRF" \
  -d '{"handle":"admin","password":"admin"}')
echo "Login: $LOGIN"

# Step 3: Get characters list
echo ""
echo "=== 3. Character list ==="
CHARLIST=$(curl -s -b $COOKIE_JAR -X POST http://localhost:8000/api/characters/all \
  -H "Content-Type: application/json" \
  -H "X-CSRF-Token: $CSRF" \
  -d '{}')
echo "Chars (status line only):"
echo "$CHARLIST" | python3 -c "
import sys, json
try:
    data = json.loads(sys.stdin.read())
    if isinstance(data, list):
        print(f'  Found {len(data)} characters')
        for c in data: print(f'  - {c.get(\"name\",\"?\")} ({c.get(\"avatar\",\"?\")})')
    elif isinstance(data, dict):
        for k,v in data.items(): print(f'  {k}: {v}')
    else:
        print(f'  Type: {type(data).__name__}')
except:
    print(f'  Raw: {sys.stdin.read()[:200]}')
" 2>/dev/null

# Step 4: Test import with a PNG character card
echo ""
echo "=== 4. Import test ==="
# Create a minimal test PNG with character data in tEXt chunk
python3 -c "
import struct, zlib, json

# Create minimal character JSON for test
chara_json = json.dumps({
    'name': 'TestImport',
    'description': 'Auto-imported test character'
})

# Build a minimal PNG with a 'chara' tEXt chunk
def make_chunk(chunk_type, data):
    length = len(data)
    crc = zlib.crc32(chunk_type + data) & 0xffffffff
    return struct.pack('>I', length) + chunk_type + data + struct.pack('>I', crc)

# PNG signature
png = b'\x89PNG\r\n\x1a\n'

# IHDR chunk (1x1 pixel grayscale)
ihdr_data = struct.pack('>IIBBBBB', 1, 1, 8, 2, 0, 0, 0)
png += make_chunk(b'IHDR', ihdr_data)

# tEXt chunk with character data
text_data = b'chara\x00' + chara_json.encode('utf-8')
png += make_chunk(b'tEXt', text_data)

# IDAT chunk (minimal image data)
idat_data = zlib.compress(b'\x00\xff')
png += make_chunk(b'IDAT', idat_data)

# IEND chunk
png += make_chunk(b'IEND', b'')

with open('/tmp/test_char.png', 'wb') as f:
    f.write(png)
print('Created test_char.png')
"

# Upload the test PNG
RESPONSE=$(curl -s -b $COOKIE_JAR -X POST http://localhost:8000/api/characters/import \
  -H "X-CSRF-Token: $CSRF" \
  -F "avatar=@/tmp/test_char.png;type=image/png" \
  -F "file_type=png")
echo "Import response: $RESPONSE"

# Step 5: Check if character was imported
echo ""
echo "=== 5. Character list after import ==="
CHARLIST2=$(curl -s -b $COOKIE_JAR -X POST http://localhost:8000/api/characters/all \
  -H "Content-Type: application/json" \
  -H "X-CSRF-Token: $CSRF" \
  -d '{}')
echo "$CHARLIST2" | python3 -c "
import sys, json
try:
    data = json.loads(sys.stdin.read())
    if isinstance(data, list):
        print(f'  Found {len(data)} characters')
        for c in data: print(f'  - {c.get(\"name\",\"?\")} ({c.get(\"avatar\",\"?\")})')
    else:
        for k,v in data.items(): print(f'  {k}: {v}')
except:
    print('Could not parse')
" 2>/dev/null

echo ""
echo "=== Done ==="
