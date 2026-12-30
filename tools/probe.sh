#!/usr/bin/env bash
#
# Temporary. Reports what the PR build account can reach. Prints no secrets and
# changes nothing. Fails when the account has access it should not have.

bad=0
echo "PROBE account: $(gcloud auth list --filter=status:ACTIVE --format='value(account)')"

if gcloud secrets versions access "$APP_KEY_SECRET" >/dev/null 2>/tmp/key.err; then
  echo "PROBE key: READABLE"
  bad=1
else
  echo "PROBE key: refused, $(grep -oE 'PERMISSION_DENIED|NOT_FOUND|UNAUTHENTICATED' /tmp/key.err | head -1)"
fi

url="https://storage.googleapis.com/storage/v1/b/assets-05.object.dc-04.armada.routed.cloud/iam/testPermissions"
url="$url?permissions=storage.objects.create&permissions=storage.objects.delete&permissions=storage.objects.list"
code=$(curl -s -o /tmp/bucket.json -w '%{http_code}' -H "Authorization: Bearer $(gcloud auth print-access-token)" "$url")
echo "PROBE bucket: HTTP $code, granted: $(grep -oE '"storage\.objects\.[a-z]+"' /tmp/bucket.json | tr '\n' ' ')"
if [[ "$code" != 200 ]] || grep -q 'storage\.objects' /tmp/bucket.json; then
  bad=1
fi

exit "$bad"
