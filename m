From: Aliaksandr Samatyia <grubian2@gmail.com>
Date: Tue, 22 Dec 2026 12:50:10 +0200
Subject: [PATCH RFC 2/3] kconfig: check fragment requests against the
 resolved configuration
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261222-kconfig-fragments-rfc-v5-v1-2-80e5089793c3@gmail.com>
References: <20261222-kconfig-fragments-rfc-v5-v1-0-80e5089793c3@gmail.com>
In-Reply-To: <20261222-kconfig-fragments-rfc-v5-v1-0-80e5089793c3@gmail.com>
To: Nathan Chancellor <nathan@kernel.org>, Nicolas Schier <nsc@kernel.org>
Cc: Julian Braha <julianbraha@gmail.com>, linux-kbuild@vger.kernel.org, 
 Jonathan Corbet <corbet@lwn.net>, Shuah Khan <skhan@linuxfoundation.org>, 
 Randy Dunlap <rdunlap@infradead.org>, 
 Thomas Bogendoerfer <tsbogend@alpha.franken.de>, linux-doc@vger.kernel.org, 
 linux-mips@vger.kernel.org, Aliaksandr Samatyia <grubian2@gmail.com>
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=openpgp-sha256; l=19657; i=grubian2@gmail.com;
 h=from:subject:message-id; bh=1Q3yYcaXoWmD21vXdXNI8sPMIxRRUMC+nLJ7MsovL10=;
 b=owJ4nJvAy8zAJXbqtMauyecKFzGeVktiyNYKfZp6z3eTgU9fxWrxtm2lhXqHRJ/92h1fJBbb9
 fV0YrDW0XUdpSwMYlwMsmKKLL42kpNNeLnOfVsvyQwzh5UJZAgDF6cATGTmBkaGdb94ZyYZ/o0/
 nPvbpF5H5rPYkan9T9gmLK2f+jJpt92GCkaGZW92el5ncror8KC48FVgtnhr7Bc9t2WWNR9b5i4
 2TxPmAQAAF0u+
X-Developer-Key: i=grubian2@gmail.com; a=openpgp;
 fpr=4D3C1993340D0ACEF6AF1903CACB28BA93CE71A2
X-Endpoint-Received: by B4 Relay for grubian2@gmail.com/default with auth_id=1963
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Applying distribution settings to an already expanded defconfig pins
values that originally followed other symbols. If B defaults to A and
both start out disabled, enabling A later leaves B explicitly disabled.

Read KCONFIG_FRAGMENT after the seed and before calculating defaults
for defconfig and olddefconfig. Check the requested values after
resolution. A leading question mark marks an optional request.

Keep the seed choice if its requested replacement is invisible. Reject
two selections in the fragment instead of relying on their order.

Honor KCONFIG_CONFIG for any output path. Clear KCONFIG_FRAGMENT only
in the MIPS submake that probes board requirements, so the final
configuration still receives the fragment. Test dependent defaults,
explicit seed values and alternate paths in the Kconfig test suite.

OpenAI Codex helped design, implement and test this change.

Cc: Jonathan Corbet <corbet@lwn.net>
Cc: Shuah Khan <skhan@linuxfoundation.org>
Cc: Randy Dunlap <rdunlap@infradead.org>
Cc: Thomas Bogendoerfer <tsbogend@alpha.franken.de>
Cc: linux-doc@vger.kernel.org
Cc: linux-mips@vger.kernel.org
Signed-off-by: Aliaksandr Samatyia <grubian2@gmail.com>
---
 Documentation/kbuild/kconfig.rst           |  27 +++++
 arch/mips/Makefile                         |   2 +-
 scripts/kconfig/conf.c                     |  19 +++-
 scripts/kconfig/confdata.c                 | 167 +++++++++++++++++++++++++++--
 scripts/kconfig/expr.h                     |   3 +
 scripts/kconfig/lkc_proto.h                |   1 +
 scripts/kconfig/tests/conftest.py          |   4 +-
 scripts/kconfig/tests/fragment/Kconfig     |  38 +++++++
 scripts/kconfig/tests/fragment/__init__.py | 107 ++++++++++++++++++
 scripts/kconfig/tests/fragment/config      |   2 +
 10 files changed, 357 insertions(+), 13 deletions(-)

diff --git a/Documentation/kbuild/kconfig.rst b/Documentation/kbuild/kconfig.rst
index e35dd1d5f..55f46e598 100644
--- a/Documentation/kbuild/kconfig.rst
+++ b/Documentation/kbuild/kconfig.rst
@@ -72,6 +72,33 @@ Environment variables for ``*config``:
     with its value when saving the configuration, instead of using the
     default, ``CONFIG_``.
 
+``KCONFIG_FRAGMENT``
+    For ``defconfig`` and ``olddefconfig``, read this file after the seed
+    configuration, before calculating dependent defaults. The fragment
+    applies regardless of the path selected by ``KCONFIG_CONFIG``.
+    Clear ``KCONFIG_FRAGMENT`` for intermediate configurations that
+    should use the seed alone.
+
+    Use one assignment per line, such as ``CONFIG_DRIVER=m``. Kconfig reads
+    the value according to the symbol's declared type. Strings may be quoted
+    using normal .config escaping or supplied literally if they do not start
+    with a double quote. Hexadecimal values may omit the 0x prefix.
+    Prefix an optional assignment with a question mark, e.g.
+    ``?CONFIG_DRIVER=m``. A fragment can replace an existing choice selection.
+    Selecting two members of one choice in the fragment is an error.
+
+    Unknown symbols, invalid values and unmet requests fail the operation.
+    Optional requests produce warnings instead. Malformed input and
+    conflicting choice selections always fail. For example, a fragment
+    enabling a subsystem and requesting an optional driver could contain::
+
+        CONFIG_NET=y
+        ?CONFIG_DUMMY=m
+
+    Apply it before calculating defaults with::
+
+        make KCONFIG_FRAGMENT="$PWD/local.config" defconfig
+
 Environment variables for ``{allyes/allmod/allno/alldef/rand}config``:
 
 ``KCONFIG_ALLCONFIG``
diff --git a/arch/mips/Makefile b/arch/mips/Makefile
index c84e5dbcb..6c86c2764 100644
--- a/arch/mips/Makefile
+++ b/arch/mips/Makefile
@@ -525,7 +525,7 @@ $(generic_defconfigs):
 		grep -Ev '^#'
 	$(Q)cp $(KCONFIG_CONFIG) $(objtree)/.config.$@
 	$(Q)$(MAKE) -f $(srctree)/Makefile olddefconfig \
-		KCONFIG_CONFIG=$(objtree)/.config.$@ >/dev/null
+		KCONFIG_CONFIG=$(objtree)/.config.$@ KCONFIG_FRAGMENT= >/dev/null
 	$(Q)$(CONFIG_SHELL) $(srctree)/arch/$(ARCH)/tools/generic-board-config.sh \
 		$(srctree) $(objtree) $(objtree)/.config.$@ $(KCONFIG_CONFIG) \
 		"$(origin BOARDS)" $(BOARDS)
diff --git a/scripts/kconfig/conf.c b/scripts/kconfig/conf.c
index 31c6fd25e..50f89439a 100644
--- a/scripts/kconfig/conf.c
+++ b/scripts/kconfig/conf.c
@@ -690,6 +690,19 @@ static void conf_usage(const char *progname)
 	printf("  kconfig_file            Top-level Kconfig file.\n");
 }
 
+static int read_defconfig(const char *seed)
+{
+	const char *fragment = getenv("KCONFIG_FRAGMENT");
+
+	if (!fragment || !*fragment)
+		return conf_read(seed);
+	if (conf_read_simple(seed, S_DEF_USER) && seed)
+		return 1;
+	if (conf_errors() || conf_read_fragment(fragment))
+		exit(1);
+	return 0;
+}
+
 int main(int ac, char **av)
 {
 	const char *progname = av[0];
@@ -744,7 +757,7 @@ int main(int ac, char **av)
 
 	switch (input_mode) {
 	case defconfig:
-		if (conf_read(defconfig_file)) {
+		if (read_defconfig(defconfig_file)) {
 			fprintf(stderr,
 				"***\n"
 				  "*** Can't find default configuration \"%s\"!\n"
@@ -759,12 +772,14 @@ int main(int ac, char **av)
 	case oldconfig:
 	case listnewconfig:
 	case helpnewconfig:
-	case olddefconfig:
 	case yes2modconfig:
 	case mod2yesconfig:
 	case mod2noconfig:
 		conf_read(NULL);
 		break;
+	case olddefconfig:
+		read_defconfig(NULL);
+		break;
 	case allnoconfig:
 	case allyesconfig:
 	case allmodconfig:
diff --git a/scripts/kconfig/confdata.c b/scripts/kconfig/confdata.c
index b4a339080..c9974eceb 100644
--- a/scripts/kconfig/confdata.c
+++ b/scripts/kconfig/confdata.c
@@ -330,10 +330,15 @@ static int conf_parse_line(char *line, char **name, char **value)
 	return 1;
 }
 
-static int conf_set_sym_val(struct symbol *sym, int def, char *p)
+static int conf_set_sym_val(struct symbol *sym, int def, char *p, bool fragment)
 {
 	int def_flags = SYMBOL_DEF << def;
-	bool from_config = def != S_DEF_AUTO;
+	bool from_config = def != S_DEF_AUTO && !fragment;
+
+	/* Historical .config input accepts just the first character. */
+	if (fragment && (sym->type == S_TRISTATE || sym->type == S_BOOLEAN) &&
+	    strlen(p) != 1)
+		return 1;
 
 	switch (sym->type) {
 	case S_TRISTATE:
@@ -359,8 +364,8 @@ static int conf_set_sym_val(struct symbol *sym, int def, char *p)
 				     p, sym->name);
 		return 1;
 	case S_STRING:
-		/* auto.conf is unescaped. */
-		if (from_config && *p == '"') {
+		/* auto.conf is unescaped. Fragments also accept literal strings. */
+		if (def != S_DEF_AUTO && *p == '"') {
 			char *src, *dst = p;
 
 			for (src = p + 1; *src && *src != '"'; src++) {
@@ -371,8 +376,9 @@ static int conf_set_sym_val(struct symbol *sym, int def, char *p)
 				}
 				*dst++ = *src;
 			}
-			if (*src != '"') {
-				conf_warning("invalid string found");
+			if (*src != '"' || (fragment && src[1])) {
+				if (from_config)
+					conf_warning("invalid string found");
 				return 1;
 			}
 			*dst = '\0';
@@ -388,7 +394,16 @@ static int conf_set_sym_val(struct symbol *sym, int def, char *p)
 				conf_warning("value '%s' for %s is outside the 64-bit %s integer bounds",
 					     p, sym->name,
 					     sym->type == S_INT ? "signed" : "unsigned");
-			sym->def[def].val = xstrdup(p);
+			if (fragment)
+				free(sym->def[def].val);
+			if (fragment && sym->type == S_HEX && strncasecmp(p, "0x", 2)) {
+				size_t size = strlen(p) + 3;
+
+				sym->def[def].val = xmalloc(size);
+				snprintf(sym->def[def].val, size, "0x%s", p);
+			} else {
+				sym->def[def].val = xstrdup(p);
+			}
 			sym->flags |= def_flags;
 		} else {
 			if (from_config)
@@ -545,7 +560,7 @@ int conf_read_simple(const char *name, int def)
 		if (sym->flags & def_flags)
 			conf_warning("override: reassigning to symbol %s", sym->name);
 
-		if (conf_set_sym_val(sym, def, val))
+		if (conf_set_sym_val(sym, def, val, false))
 			continue;
 
 		if (def != S_DEF_USER)
@@ -566,6 +581,142 @@ int conf_read_simple(const char *name, int def)
 	return 0;
 }
 
+struct fragment_entry {
+	struct list_head link;
+	char *line, *name, *value;
+	struct symbol *sym;
+	bool optional, invalid;
+};
+
+static bool fragment_check(struct fragment_entry *e)
+{
+	struct symbol *sym = e->sym;
+	const char *level = e->optional ? "warning" : "error";
+	const char *actual;
+
+	if (!sym) {
+		fprintf(stderr, "%s: unused option: %s (unknown symbol, wanted '%s')\n",
+			level, e->name, e->value);
+	} else if (e->invalid) {
+		fprintf(stderr, "%s: invalid %s for %s: '%s'\n", level,
+			sym_type_name(sym->type), e->name, e->value);
+	} else if (sym->flags & SYMBOL_TRANS) {
+		return true;
+	} else if (!(sym->flags & SYMBOL_WRITE)) {
+		if ((sym->type == S_TRISTATE || sym->type == S_BOOLEAN) && !strcmp(e->value, "n"))
+			return true;
+		fprintf(stderr, "%s: unused option: %s (unmet dependencies, wanted '%s')\n",
+			level, e->name, e->value);
+	} else {
+		if (!sym_user_value_changed(sym))
+			return true;
+		actual = sym_get_string_value(sym);
+		fprintf(stderr, "%s: option not set correctly: %s (wanted '%s', got '%s')\n",
+			level, e->name, e->value, actual);
+	}
+	return e->optional;
+}
+
+int conf_read_fragment(const char *path)
+{
+	size_t size = 0;
+	struct fragment_entry *e, *next;
+	struct symbol *sym;
+	LIST_HEAD(entries);
+	FILE *in = fopen(path, "r");
+	char *line = NULL;
+	int lineno = 0, failed = 0;
+
+	if (!in) {
+		perror(path);
+		return 1;
+	}
+
+	while (getline_stripped(&line, &size, in) >= 0) {
+		struct menu *choice;
+		bool optional = *line == '?';
+		char *name, *value;
+		int parsed;
+
+		lineno++;
+		if (optional && !line[1])
+			goto malformed;
+		parsed = conf_parse_line(line + optional, &name, &value);
+		if (!parsed)
+			continue;
+		if (parsed < 0 || !*name)
+			goto malformed;
+		for (char *p = name; *p; p++)
+			if (!isalnum((unsigned char)*p) && *p != '_')
+				goto malformed;
+
+		e = xcalloc(1, sizeof(*e));
+		e->line = line;
+		e->name = name;
+		e->value = value;
+		e->optional = optional;
+		list_add_tail(&e->link, &entries);
+		line = NULL;
+		size = 0;
+
+		sym = sym_find(name);
+		if (!sym || sym->type == S_UNKNOWN || (sym->flags & SYMBOL_CONST))
+			continue;
+		if (sym->flags & SYMBOL_FRAGMENT) {
+			fprintf(stderr, "%s:%d: duplicate setting: %s\n", path, lineno, name);
+			goto fail;
+		}
+		e->sym = sym;
+		e->invalid = conf_set_sym_val(sym, S_DEF_USER, value, true);
+		choice = sym_get_choice_menu(sym);
+		if (choice && e->invalid)
+			continue;
+
+		/*
+		 * Only positive requests move to the front. This preserves the
+		 * fallback order and puts any previous selection at the head.
+		 */
+		if (choice && sym->def[S_DEF_USER].tri == yes) {
+			struct symbol *first = list_first_entry(&choice->choice_members,
+								struct symbol, choice_link);
+
+			if ((first->flags & SYMBOL_FRAGMENT) && first->def[S_DEF_USER].tri == yes) {
+				fprintf(stderr, "conflicting choice: %s and %s\n",
+					first->name, name);
+				goto fail;
+			}
+			list_move(&sym->choice_link, &choice->choice_members);
+		}
+		sym->flags |= SYMBOL_FRAGMENT;
+	}
+	if (ferror(in)) {
+		perror(path);
+		goto fail;
+	}
+
+	sym_calc_value(modules_sym);
+	sym_clear_all_valid();
+	list_for_each_entry(e, &entries, link) {
+		sym_calc_value(e->sym);
+		failed |= !fragment_check(e);
+	}
+	goto out;
+
+malformed:
+	fprintf(stderr, "%s:%d: invalid fragment line\n", path, lineno);
+fail:
+	failed = 1;
+out:
+	list_for_each_entry_safe(e, next, &entries, link) {
+		list_del(&e->link);
+		free(e->line);
+		free(e);
+	}
+	free(line);
+	fclose(in);
+	return failed;
+}
+
 int conf_read(const char *name)
 {
 	struct symbol *sym;
diff --git a/scripts/kconfig/expr.h b/scripts/kconfig/expr.h
index b580f9fa0..cdf6b353e 100644
--- a/scripts/kconfig/expr.h
+++ b/scripts/kconfig/expr.h
@@ -151,6 +151,9 @@ struct symbol {
 #define SYMBOL_CHECKED    0x2000  /* used during dependency checking */
 #define SYMBOL_WARNED     0x8000  /* warning has been issued */
 
+/* Only set for the final configuration with a fragment. */
+#define SYMBOL_FRAGMENT     0x0002  /* explicitly requested */
+
 /* Set when symbol.def[] is used */
 #define SYMBOL_DEF        0x10000  /* First bit of SYMBOL_DEF */
 #define SYMBOL_DEF_USER   0x10000  /* symbol.def[S_DEF_USER] is valid */
diff --git a/scripts/kconfig/lkc_proto.h b/scripts/kconfig/lkc_proto.h
index 2e736434b..41a2becac 100644
--- a/scripts/kconfig/lkc_proto.h
+++ b/scripts/kconfig/lkc_proto.h
@@ -7,6 +7,7 @@
 /* confdata.c */
 void conf_parse(const char *name);
 int conf_read(const char *name);
+int conf_read_fragment(const char *path);
 int conf_read_simple(const char *name, int);
 int conf_write_defconfig(const char *name);
 int conf_write(const char *name);
diff --git a/scripts/kconfig/tests/conftest.py b/scripts/kconfig/tests/conftest.py
index 38e6ab2c2..2c024c82e 100644
--- a/scripts/kconfig/tests/conftest.py
+++ b/scripts/kconfig/tests/conftest.py
@@ -170,14 +170,14 @@ class Conf:
         """
         return self._run_conf('--olddefconfig', dot_config=dot_config, **kw)
 
-    def defconfig(self, defconfig):
+    def defconfig(self, defconfig, **kw):
         """Run defconfig.
 
         defconfig: defconfig file for input
         returncode: exit status of the Kconfig executable
         """
         defconfig_path = os.path.join(self._test_dir, defconfig)
-        return self._run_conf('--defconfig={}'.format(defconfig_path))
+        return self._run_conf('--defconfig={}'.format(defconfig_path), **kw)
 
     def _allconfig(self, mode, all_config, extra_env=None):
         extra_env = dict(extra_env) if extra_env else {}
diff --git a/scripts/kconfig/tests/fragment/Kconfig b/scripts/kconfig/tests/fragment/Kconfig
new file mode 100644
index 000000000..64736f6f9
--- /dev/null
+++ b/scripts/kconfig/tests/fragment/Kconfig
@@ -0,0 +1,38 @@
+config MODULES
+	bool "Modules"
+	modules
+
+config DRIVER
+	tristate "Driver"
+
+config BUILTIN
+	tristate "Normally built in"
+	default y
+
+config TEXT
+	string "Text"
+
+config ADDR
+	hex "Address"
+
+config ENABLE
+	bool "Enable"
+
+config FOLLOW
+	bool "Follow enable"
+	default ENABLE
+
+config HIDDEN
+	bool "Hidden"
+	depends on ENABLE
+
+choice
+	prompt "Pick one"
+
+config FIRST
+	bool "First"
+
+config SECOND
+	bool "Second"
+
+endchoice
diff --git a/scripts/kconfig/tests/fragment/__init__.py b/scripts/kconfig/tests/fragment/__init__.py
new file mode 100644
index 000000000..157f00c46
--- /dev/null
+++ b/scripts/kconfig/tests/fragment/__init__.py
@@ -0,0 +1,107 @@
+# SPDX-License-Identifier: GPL-2.0
+"""Check requests against the resolved configuration, independent of the seed."""
+
+
+def apply(conf, tmp_path, contents, **kwargs):
+    fragment = tmp_path / 'fragment'
+    fragment.write_text(contents)
+    env = {
+        'KCONFIG_FRAGMENT': str(fragment),
+        'KCONFIG_WERROR': '1',
+    }
+    env.update(kwargs)
+    return conf.olddefconfig('config', extra_env=env)
+
+
+def test_dependent_default(conf, tmp_path):
+    fragment = tmp_path / 'fragment'
+    fragment.write_text('CONFIG_ENABLE=y\n')
+    env = {'KCONFIG_FRAGMENT': str(fragment)}
+
+    assert conf.defconfig('config', extra_env=env) == 0
+    assert 'CONFIG_ENABLE=y\n' in conf.config
+    assert 'CONFIG_FOLLOW=y\n' in conf.config
+
+    # An explicit value in the seed takes precedence over the default.
+    seed = tmp_path / 'seed'
+    seed.write_text('CONFIG_FOLLOW=n\n')
+    assert conf.defconfig(str(seed), extra_env=env) == 0
+    assert 'CONFIG_ENABLE=y\n' in conf.config
+    assert '# CONFIG_FOLLOW is not set\n' in conf.config
+
+
+def test_output_path(conf, tmp_path):
+    fragment = tmp_path / 'fragment'
+    for path in ('./.config', str(tmp_path / 'custom.config')):
+        env = {'KCONFIG_CONFIG': path, 'KCONFIG_FRAGMENT': str(fragment)}
+        fragment.write_text('CONFIG_ENABLE=y\n')
+        assert conf.defconfig('config', out_file=path, extra_env=env) == 0
+        assert 'CONFIG_FOLLOW=y\n' in conf.config
+
+        fragment.write_text('CONFIG_TEXT=custom\n')
+        assert conf.olddefconfig('config', out_file=path, extra_env=env) == 0
+        assert 'CONFIG_TEXT="custom"\n' in conf.config
+
+
+def test_values(conf, tmp_path):
+    assert apply(conf, tmp_path, 'CONFIG_TEXT=0\nCONFIG_ADDR=ff\n') == 0
+    assert 'CONFIG_TEXT="0"\n' in conf.config
+    assert 'CONFIG_ADDR=0xff\n' in conf.config
+    assert apply(conf, tmp_path, 'CONFIG_TEXT="a # \\"b\\""\n') == 0
+    assert 'CONFIG_TEXT="a # \\"b\\""\n' in conf.config
+
+
+def test_optional(conf, tmp_path):
+    assert apply(conf, tmp_path, '?CONFIG_MISSING=y\n?CONFIG_HIDDEN=y\n') == 0
+    assert 'warning: unused option: MISSING' in conf.stderr
+    assert 'warning: unused option: HIDDEN' in conf.stderr
+
+
+def test_strict(conf, tmp_path):
+    assert apply(conf, tmp_path, 'CONFIG_MISSING=y\nCONFIG_HIDDEN=y\n') != 0
+    assert 'error: unused option: MISSING' in conf.stderr
+    assert 'error: unused option: HIDDEN' in conf.stderr
+    assert apply(conf, tmp_path, 'CONFIG_ENABLE=yes\n') != 0
+
+
+def test_choice(conf, tmp_path):
+    assert apply(conf, tmp_path, 'CONFIG_SECOND=y\n') == 0
+    assert 'CONFIG_SECOND=y\n' in conf.config
+    assert not conf.stderr
+    assert apply(conf, tmp_path, 'CONFIG_FIRST=y\nCONFIG_SECOND=y\n') != 0
+    assert 'conflicting choice' in conf.stderr
+
+
+def test_choice_fallback(conf, tmp_path):
+    assert apply(conf, tmp_path, '?CONFIG_FIRST=n\n?CONFIG_SECOND=n\n') == 0
+    assert 'CONFIG_SECOND=y\n' in conf.config
+
+
+def test_assignment_syntax(conf, tmp_path):
+    assert apply(conf, tmp_path, '# comment\r\n# CONFIG_MODULES is not set\r\n'
+                 '?CONFIG_MISSING=n\r\nCONFIG_TEXT=a=b') == 0
+    assert '# CONFIG_MODULES is not set\n' in conf.config
+    assert 'CONFIG_TEXT="a=b"\n' in conf.config
+    assert 'warning: unused option: MISSING' in conf.stderr
+    for line in ('?', 'CONFIG_TEXT', 'CONFIG_=y', 'CONFIG_BAD-NAME=y',
+                 'CONFIG_TEXT="truncated\\', 'CONFIG_TEXT="value"junk'):
+        assert apply(conf, tmp_path, line) != 0
+
+
+def test_seed_syntax(conf, tmp_path):
+    # Ordinary .config input allows a trailing suffix and ignores unquoted strings.
+    seed = tmp_path / 'seed'
+    seed.write_text('CONFIG_ENABLE=yes\nCONFIG_TEXT=0\nCONFIG_ADDR=ff\n')
+    assert conf.olddefconfig(str(seed)) == 0
+    assert 'CONFIG_ENABLE=y\n' in conf.config
+    assert 'CONFIG_TEXT=""\n' in conf.config
+    assert 'CONFIG_ADDR=ff\n' in conf.config
+
+
+def test_fragment_errors(conf, tmp_path):
+    assert apply(conf, tmp_path, 'CONFIG_FIRST=y\nCONFIG_FIRST=n\n') != 0
+    assert 'duplicate setting' in conf.stderr
+    assert apply(conf, tmp_path, 'CONFIG_ENABLE=y\nCONFIG_HIDDEN=y\n') == 0
+    assert 'CONFIG_HIDDEN=y\n' in conf.config
+    assert apply(conf, tmp_path, 'CONFIG_HIDDEN=y\nCONFIG_ENABLE=y\n') == 0
+    assert 'CONFIG_HIDDEN=y\n' in conf.config
diff --git a/scripts/kconfig/tests/fragment/config b/scripts/kconfig/tests/fragment/config
new file mode 100644
index 000000000..f3ec4a61f
--- /dev/null
+++ b/scripts/kconfig/tests/fragment/config
@@ -0,0 +1,2 @@
+CONFIG_MODULES=y
+CONFIG_FIRST=y

-- 
2.56.1

