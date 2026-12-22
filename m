From: Aliaksandr Samatyia <grubian2@gmail.com>
Date: Tue, 22 Dec 2026 12:50:09 +0200
Subject: [PATCH RFC 1/3] kconfig: share assignment parsing between
 configuration readers
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261222-kconfig-fragments-rfc-v5-v1-1-80e5089793c3@gmail.com>
References: <20261222-kconfig-fragments-rfc-v5-v1-0-80e5089793c3@gmail.com>
In-Reply-To: <20261222-kconfig-fragments-rfc-v5-v1-0-80e5089793c3@gmail.com>
To: Nathan Chancellor <nathan@kernel.org>, Nicolas Schier <nsc@kernel.org>
Cc: Julian Braha <julianbraha@gmail.com>, linux-kbuild@vger.kernel.org, 
 Aliaksandr Samatyia <grubian2@gmail.com>
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=openpgp-sha256; l=5436; i=grubian2@gmail.com;
 h=from:subject:message-id; bh=7Ypt/U8FV0S3Scj9QXifIdY9FmVOIGr+0hJqgoVKThA=;
 b=owJ4nJvAy8zAJXbqtMauyecKFzGeVktiyNYKfTqljkPsR2G8wJvHjxYWT1TT/XbyRPbVII+uO
 asOW9ZunxXTUcrCIMbFICumyOJrIznZhJfr3Lf1kswwc1iZQIYwcHEKwETOXGFk+G/zd5Vz2asc
 lpUsX0VPf6/sdX+2Lky4bmZR9lp5T2F7HUaGw855GtoPuW0D33/4G72L8eyrogjDUMGwaewvtv4
 p/yjLDABGAEtu
X-Developer-Key: i=grubian2@gmail.com; a=openpgp;
 fpr=4D3C1993340D0ACEF6AF1903CACB28BA93CE71A2
X-Endpoint-Received: by B4 Relay for grubian2@gmail.com/default with auth_id=1963
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Separate splitting a line into a symbol name and value from looking up
the symbol and deciding what to do with an invalid assignment. This
lets a fragment reader reuse the .config syntax while treating malformed
input as an error.

Decode quoted strings in place with separate read and write pointers.
This also avoids moving the rest of the line for each escaped character.
Keep the existing treatment of unquoted .config strings and unescaped
auto.conf values.

OpenAI Codex helped design, implement and test this change.

Signed-off-by: Aliaksandr Samatyia <grubian2@gmail.com>
---
 scripts/kconfig/confdata.c | 102 +++++++++++++++++++++++----------------------
 1 file changed, 52 insertions(+), 50 deletions(-)

diff --git a/scripts/kconfig/confdata.c b/scripts/kconfig/confdata.c
index 2227d89d6..b4a339080 100644
--- a/scripts/kconfig/confdata.c
+++ b/scripts/kconfig/confdata.c
@@ -306,9 +306,34 @@ static const char *conf_get_rustccfg_name(void)
 	return name ? name : "include/generated/rustc_cfg";
 }
 
-static int conf_set_sym_val(struct symbol *sym, int def, int def_flags, char *p)
+/* Return 1 for an assignment, 0 for a comment or blank line, -1 for malformed input. */
+static int conf_parse_line(char *line, char **name, char **value)
 {
-	char *p2;
+	const char *prefix = CONFIG_;
+	size_t len = strlen(prefix);
+	bool unset = !strncmp(line, "# ", 2);
+	char *p = unset ? line + 2 : line;
+	char *end;
+
+	if (!*line || (*line == '#' && !unset))
+		return 0;
+	if (strncmp(p, prefix, len))
+		return unset ? 0 : -1;
+	p += len;
+	end = strchr(p, unset ? ' ' : '=');
+	if (!end || (unset && strcmp(end, " is not set")))
+		return -1;
+
+	*end = '\0';
+	*name = p;
+	*value = unset ? "n" : end + 1;
+	return 1;
+}
+
+static int conf_set_sym_val(struct symbol *sym, int def, char *p)
+{
+	int def_flags = SYMBOL_DEF << def;
+	bool from_config = def != S_DEF_AUTO;
 
 	switch (sym->type) {
 	case S_TRISTATE:
@@ -329,33 +354,36 @@ static int conf_set_sym_val(struct symbol *sym, int def, int def_flags, char *p)
 			sym->flags |= def_flags;
 			break;
 		}
-		if (def != S_DEF_AUTO)
+		if (from_config)
 			conf_warning("symbol value '%s' invalid for %s",
 				     p, sym->name);
 		return 1;
 	case S_STRING:
-		/* No escaping for S_DEF_AUTO (include/config/auto.conf) */
-		if (def != S_DEF_AUTO) {
-			if (*p++ != '"')
-				break;
-			for (p2 = p; (p2 = strpbrk(p2, "\"\\")); p2++) {
-				if (*p2 == '"') {
-					*p2 = 0;
-					break;
+		/* auto.conf is unescaped. */
+		if (from_config && *p == '"') {
+			char *src, *dst = p;
+
+			for (src = p + 1; *src && *src != '"'; src++) {
+				if (*src == '\\') {
+					src++;
+					if (!*src)
+						break;
 				}
-				memmove(p2, p2 + 1, strlen(p2));
+				*dst++ = *src;
 			}
-			if (!p2) {
+			if (*src != '"') {
 				conf_warning("invalid string found");
 				return 1;
 			}
+			*dst = '\0';
+		} else if (from_config) {
+			return 0;
 		}
 		/* fall through */
 	case S_INT:
 	case S_HEX:
 		if (sym_string_valid(sym, p)) {
-			if (def != S_DEF_AUTO &&
-			    !sym_string_check_bounds(sym, p))
+			if (from_config && !sym_string_check_bounds(sym, p))
 				/* hex uses 64-bit unsigned integer */
 				conf_warning("value '%s' for %s is outside the 64-bit %s integer bounds",
 					     p, sym->name,
@@ -363,7 +391,7 @@ static int conf_set_sym_val(struct symbol *sym, int def, int def_flags, char *p)
 			sym->def[def].val = xstrdup(p);
 			sym->flags |= def_flags;
 		} else {
-			if (def != S_DEF_AUTO)
+			if (from_config)
 				conf_warning("symbol value '%s' invalid for %s",
 					     p, sym->name);
 			return 1;
@@ -403,7 +431,8 @@ int conf_read_simple(const char *name, int def)
 	char *p, *val;
 	struct symbol *sym;
 	int def_flags;
-	const char *warn_unknown, *sym_name;
+	char *sym_name;
+	const char *warn_unknown;
 
 	warn_unknown = getenv("KCONFIG_WARN_UNKNOWN_SYMBOLS");
 	if (name) {
@@ -484,41 +513,14 @@ int conf_read_simple(const char *name, int def)
 
 	while (getline_stripped(&line, &line_asize, in) != -1) {
 		struct menu *choice;
+		int parsed;
 
 		conf_lineno++;
-
-		if (!line[0]) /* blank line */
+		parsed = conf_parse_line(line, &sym_name, &val);
+		if (parsed <= 0) {
+			if (parsed < 0 && *line != '#')
+				conf_warning("unexpected data: %s", line);
 			continue;
-
-		if (line[0] == '#') {
-			if (line[1] != ' ')
-				continue;
-			p = line + 2;
-			if (memcmp(p, CONFIG_, strlen(CONFIG_)))
-				continue;
-			sym_name = p + strlen(CONFIG_);
-			p = strchr(sym_name, ' ');
-			if (!p)
-				continue;
-			*p++ = 0;
-			if (strcmp(p, "is not set"))
-				continue;
-
-			val = "n";
-		} else {
-			if (memcmp(line, CONFIG_, strlen(CONFIG_))) {
-				conf_warning("unexpected data: %s", line);
-				continue;
-			}
-
-			sym_name = line + strlen(CONFIG_);
-			p = strchr(sym_name, '=');
-			if (!p) {
-				conf_warning("unexpected data: %s", line);
-				continue;
-			}
-			*p = 0;
-			val = p + 1;
 		}
 
 		sym = sym_find(sym_name);
@@ -543,7 +545,7 @@ int conf_read_simple(const char *name, int def)
 		if (sym->flags & def_flags)
 			conf_warning("override: reassigning to symbol %s", sym->name);
 
-		if (conf_set_sym_val(sym, def, def_flags, val))
+		if (conf_set_sym_val(sym, def, val))
 			continue;
 
 		if (def != S_DEF_USER)

-- 
2.56.1

