# Puts back the job token that an earlier apps.sh took out of git's configuration.
git config --global --get http.https://github.com/.extraheader >/dev/null || git config --global http.https://github.com/.extraheader "AUTHORIZATION: basic $(printf 'x-access-token:%s' "$GH_TOKEN" | base64 -w0)"
