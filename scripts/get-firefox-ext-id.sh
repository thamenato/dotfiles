#!/usr/bin/env bash
# Print the extension ID of a Firefox add-on, from its .xpi download link.
# Usage: get-firefox-ext-id.sh LINK

link=${1:?missing LINK}

ext_name=$(
    echo "$link" \
     | sed -E 's|https://addons.mozilla.org/firefox/downloads/file/[0-9]+/([^/]+)-[^/]+\.xpi|\1|' \
     | tr '_' '-'
)
download=$(
    echo "$ext_name" \
     | awk '{print "https://addons.mozilla.org/firefox/downloads/latest/" $1 "/latest.xpi"}'
)
cd $(mktemp -d)
wget "$download"
unzip latest.xpi -d my-extension && cd my-extension
ext_id=$(cat manifest.json | jq -r '.browser_specific_settings.gecko.id')
echo "\"${ext_id}\" = \"${ext_name}\";"
