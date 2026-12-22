From: Aliaksandr Samatyia <grubian2@gmail.com>
Date: Tue, 22 Dec 2026 12:50:11 +0200
Subject: [PATCH RFC 3/3] kconfig: allow module defaults when applying a
 fragment
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261222-kconfig-fragments-rfc-v5-v1-3-80e5089793c3@gmail.com>
References: <20261222-kconfig-fragments-rfc-v5-v1-0-80e5089793c3@gmail.com>
In-Reply-To: <20261222-kconfig-fragments-rfc-v5-v1-0-80e5089793c3@gmail.com>
To: Nathan Chancellor <nathan@kernel.org>, Nicolas Schier <nsc@kernel.org>
Cc: Julian Braha <julianbraha@gmail.com>, linux-kbuild@vger.kernel.org, 
 Jonathan Corbet <corbet@lwn.net>, Shuah Khan <skhan@linuxfoundation.org>, 
 Randy Dunlap <rdunlap@infradead.org>, linux-doc@vger.kernel.org, 
 Aliaksandr Samatyia <grubian2@gmail.com>
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=openpgp-sha256; l=5856; i=grubian2@gmail.com;
 h=from:subject:message-id; bh=UMelrET3R4EH4/Kv6K8Q5QhWih8VyVz2lZ5KuADZteQ=;
 b=owJ4nJvAy8zAJXbqtMauyecKFzGeVktiyNYKfaZp9S13qrFaTWnE3qaW280xUxRC+I4tTVzf8
 OFSfOFj34MdpSwMYlwMsmKKLL42kpNNeLnOfVsvyQwzh5UJZAgDF6cATKSzmpHhaNaeq++1Zme1
 6oZkiJhemSMSbdIXw/DKirmlYIW+ltwBRoYrBzYqr1x7QuSIl4s596yDMhZSkk1uLs8DTVXuGsy
 +coINACOeRr8=
X-Developer-Key: i=grubian2@gmail.com; a=openpgp;
 fpr=4D3C1993340D0ACEF6AF1903CACB28BA93CE71A2
X-Endpoint-Received: by B4 Relay for grubian2@gmail.com/default with auth_id=1963
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

A distribution may want modular drivers while keeping boolean options
at their normal defaults. allmodconfig also enables booleans. Setting
every tristate to m in a fragment would override explicit selections
and report unmet requests for unavailable drivers.

Let KCONFIG_DEFAULT_MODULES select a module for eligible tristates
during value calculation, after processing transitional symbols. The
keep-builtin mode retains built-in seed values and built-in defaults.
Leave explicit fragment values, choices and kernels without module
support alone.

OpenAI Codex helped design, implement and test this change.

Cc: Jonathan Corbet <corbet@lwn.net>
Cc: Shuah Khan <skhan@linuxfoundation.org>
Cc: Randy Dunlap <rdunlap@infradead.org>
Cc: linux-doc@vger.kernel.org
Signed-off-by: Aliaksandr Samatyia <grubian2@gmail.com>
---
 Documentation/kbuild/kconfig.rst           |  7 +++++++
 scripts/kconfig/confdata.c                 | 30 ++++++++++++++++++++++++++++++
 scripts/kconfig/expr.h                     |  2 ++
 scripts/kconfig/symbol.c                   |  7 +++++++
 scripts/kconfig/tests/fragment/__init__.py | 16 ++++++++++++++++
 5 files changed, 62 insertions(+)

diff --git a/Documentation/kbuild/kconfig.rst b/Documentation/kbuild/kconfig.rst
index 55f46e598..d0374fb09 100644
--- a/Documentation/kbuild/kconfig.rst
+++ b/Documentation/kbuild/kconfig.rst
@@ -99,6 +99,13 @@ Environment variables for ``*config``:
 
         make KCONFIG_FRAGMENT="$PWD/local.config" defconfig
 
+``KCONFIG_DEFAULT_MODULES``
+    When applying a fragment, set this to ``1`` to prefer modules for
+    selectable tristates, overriding seed values. Use ``keep-builtin``
+    to retain built-in seed values and built-in defaults. Explicit
+    fragment settings, migrated settings and choices take precedence.
+    This has no effect when modules are disabled.
+
 Environment variables for ``{allyes/allmod/allno/alldef/rand}config``:
 
 ``KCONFIG_ALLCONFIG``
diff --git a/scripts/kconfig/confdata.c b/scripts/kconfig/confdata.c
index c9974eceb..bd5c080ba 100644
--- a/scripts/kconfig/confdata.c
+++ b/scripts/kconfig/confdata.c
@@ -617,6 +617,34 @@ static bool fragment_check(struct fragment_entry *e)
 	return e->optional;
 }
 
+static int conf_default_modules(void)
+{
+	const char *mode = getenv("KCONFIG_DEFAULT_MODULES");
+	struct symbol *sym;
+	bool keep;
+
+	if (!mode || !*mode)
+		return 0;
+	keep = !strcmp(mode, "keep-builtin");
+	if (!keep && strcmp(mode, "1")) {
+		fprintf(stderr, "invalid KCONFIG_DEFAULT_MODULES: %s\n", mode);
+		return 1;
+	}
+	if (sym_get_tristate_value(modules_sym) != yes)
+		return 0;
+
+	for_all_symbols(sym) {
+		if (sym->type != S_TRISTATE || sym->flags & (SYMBOL_FRAGMENT | SYMBOL_TRANS) ||
+		    sym_is_choice_value(sym) || sym_is_choice(sym) ||
+		    (keep && sym->def[S_DEF_USER].tri == yes))
+			continue;
+		sym->flags &= ~SYMBOL_DEF_USER;
+		sym->def[S_DEF_USER].tri = no;
+		sym->flags |= keep ? SYMBOL_KEEP_BUILTIN : SYMBOL_DEFAULT_MOD;
+	}
+	return 0;
+}
+
 int conf_read_fragment(const char *path)
 {
 	size_t size = 0;
@@ -695,6 +723,8 @@ int conf_read_fragment(const char *path)
 	}
 
 	sym_calc_value(modules_sym);
+	if (conf_default_modules())
+		goto fail;
 	sym_clear_all_valid();
 	list_for_each_entry(e, &entries, link) {
 		sym_calc_value(e->sym);
diff --git a/scripts/kconfig/expr.h b/scripts/kconfig/expr.h
index cdf6b353e..75515675d 100644
--- a/scripts/kconfig/expr.h
+++ b/scripts/kconfig/expr.h
@@ -153,6 +153,8 @@ struct symbol {
 
 /* Only set for the final configuration with a fragment. */
 #define SYMBOL_FRAGMENT     0x0002  /* explicitly requested */
+#define SYMBOL_DEFAULT_MOD  0x0004  /* prefer a module when available */
+#define SYMBOL_KEEP_BUILTIN 0x0010  /* prefer a module unless default y */
 
 /* Set when symbol.def[] is used */
 #define SYMBOL_DEF        0x10000  /* First bit of SYMBOL_DEF */
diff --git a/scripts/kconfig/symbol.c b/scripts/kconfig/symbol.c
index 27138252c..b6706309d 100644
--- a/scripts/kconfig/symbol.c
+++ b/scripts/kconfig/symbol.c
@@ -570,6 +570,13 @@ void sym_calc_value(struct symbol *sym)
 		}
 	}
 
+	/* Apply module defaults only after honoring migrated user values. */
+	if (!sym_has_value(sym) &&
+	    ((sym->flags & SYMBOL_DEFAULT_MOD) ||
+	     ((sym->flags & SYMBOL_KEEP_BUILTIN) && newval.tri != yes)) &&
+	    sym_tristate_within_range(sym, mod))
+		newval.tri = mod;
+
 	sym->curr = newval;
 	sym_validate_range(sym);
 
diff --git a/scripts/kconfig/tests/fragment/__init__.py b/scripts/kconfig/tests/fragment/__init__.py
index 157f00c46..99955e275 100644
--- a/scripts/kconfig/tests/fragment/__init__.py
+++ b/scripts/kconfig/tests/fragment/__init__.py
@@ -105,3 +105,19 @@ def test_fragment_errors(conf, tmp_path):
     assert 'CONFIG_HIDDEN=y\n' in conf.config
     assert apply(conf, tmp_path, 'CONFIG_HIDDEN=y\nCONFIG_ENABLE=y\n') == 0
     assert 'CONFIG_HIDDEN=y\n' in conf.config
+
+
+def test_modules(conf, tmp_path):
+    assert apply(conf, tmp_path, '', KCONFIG_DEFAULT_MODULES='1') == 0
+    assert 'CONFIG_DRIVER=m\n' in conf.config
+    assert 'CONFIG_BUILTIN=m\n' in conf.config
+    assert apply(conf, tmp_path, '', KCONFIG_DEFAULT_MODULES='keep-builtin') == 0
+    assert 'CONFIG_DRIVER=m\n' in conf.config
+    assert 'CONFIG_BUILTIN=y\n' in conf.config
+    assert apply(conf, tmp_path, 'CONFIG_MODULES=n\n',
+                 KCONFIG_DEFAULT_MODULES='1') == 0
+    assert '# CONFIG_DRIVER is not set\n' in conf.config
+    assert apply(conf, tmp_path, 'CONFIG_DRIVER=n\n',
+                 KCONFIG_DEFAULT_MODULES='1') == 0
+    assert '# CONFIG_DRIVER is not set\n' in conf.config
+    assert apply(conf, tmp_path, '', KCONFIG_DEFAULT_MODULES='invalid') != 0

-- 
2.56.1

