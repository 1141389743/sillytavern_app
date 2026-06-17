#!/bin/bash
echo "--- / ---"
curl -s -o /dev/null -w "%{http_code}" http://localhost:8000/
echo ""
echo "--- /version ---"
curl -s -o /dev/null -w "%{http_code}" http://localhost:8000/version
echo ""
echo "--- /csrf-token (no auth) ---"
curl -s -o /dev/null -w "%{http_code}" http://localhost:8000/csrf-token
echo ""
echo "--- /api/users/login ---"
curl -s -o /dev/null -w "%{http_code}" http://localhost:8000/api/users/login
echo ""
echo "--- /api/plugins ---"
curl -s -o /dev/null -w "%{http_code}" http://localhost:8000/api/plugins
echo ""
echo "--- /api/characters ---"
curl -s -o /dev/null -w "%{http_code}" http://localhost:8000/api/characters
echo ""
