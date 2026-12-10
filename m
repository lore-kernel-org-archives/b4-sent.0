From: Daniel Turull <daniel.turull@ericsson.com>
Date: Thu, 10 Dec 2026 14:18:34 +0000
Subject: [scarthgap][PATCH 4/7] busybox: fix CVE-2026-88831
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261210-busybox-cves-v1-4-22abfadcb8f6@ericsson.com>
References: <20261210-busybox-cves-v1-0-22abfadcb8f6@ericsson.com>
In-Reply-To: <20261210-busybox-cves-v1-0-22abfadcb8f6@ericsson.com>
To: openembedded-core@lists.openembedded.org
Cc: Daniel Turull <daniel.turull@ericsson.com>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796912318; l=6763;
 i=daniel.turull@ericsson.com; s=20261019; h=from:subject:message-id;
 bh=PMuuZopo9aTQDyyS58qq4G2NWJFX3PdsKxf5BceRnrE=;
 b=SvFosL9A/sq2OWpu+XGglLTSaOcM8DWo5LhINVsx/dxK2AGgS4rlVyj18tUGIks8PL+PDb3WN
 uvg4U8NH+EoAF+daG+8HCcEnigSjkvz2w69i23ouEjbOuaiFFSzC1ac
X-Developer-Key: i=daniel.turull@ericsson.com; a=ed25519;
 pk=1QF/qsfvjFl7t7iTI/kFZLai0GKLGnc1IqJ5WJopBbY=
X-Endpoint-Received: by B4 Relay for daniel.turull@ericsson.com/20261019 with auth_id=1240
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Backport patch to fix CVE-2026-88831.

References:
  https://nvd.nist.gov/vuln/detail/CVE-2026-88831

Upstream fix:
  https://github.com/vda-linux/busybox_mirror/commit/339e3c62f5bcf252839c8abca5325f48a22f21aa

Tested with ptest:
Before: PASSED: 622, FAILED: 0, SKIPPED: 90, ABORTED: 0
After: PASSED: 622, FAILED: 0, SKIPPED: 90, ABORTED: 0

Signed-off-by: Daniel Turull <daniel.turull@ericsson.com>
---
 .../busybox/busybox/CVE-2026-88831.patch           | 138 +++++++++++++++++++++
 meta/recipes-core/busybox/busybox_1.36.1.bb        |   1 +
 2 files changed, 139 insertions(+)

diff --git a/meta/recipes-core/busybox/busybox/CVE-2026-88831.patch b/meta/recipes-core/busybox/busybox/CVE-2026-88831.patch
new file mode 100644
index 0000000000..cbb19bed2f
--- /dev/null
+++ b/meta/recipes-core/busybox/busybox/CVE-2026-88831.patch
@@ -0,0 +1,138 @@
+From 814e149356ae42292de7e03f8f8cea134d6fcdf4 Mon Sep 17 00:00:00 2001
+From: Denys Vlasenko <vda.linux@googlemail.com>
+Date: Mon, 21 Sep 2026 04:40:37 +0200
+Subject: [PATCH] httpd: fix handling of "D:1.2.3/999"
+
+An error in allow/deny rule should be interpreted as D:0/0
+("deny all") but was interpreted as D:IP/0. Fix this.
+
+function                                             old     new   delta
+parse_conf                                          1323    1330      +7
+
+Signed-off-by: Denys Vlasenko <vda.linux@googlemail.com>
+
+CVE: CVE-2026-88831
+Upstream-Status: Backport [https://github.com/vda-linux/busybox_mirror/commit/339e3c62f5bcf252839c8abca5325f48a22f21aa]
+Signed-off-by: Daniel Turull <daniel.turull@ericsson.com>
+---
+ networking/httpd.c | 32 ++++++++++++++++++--------------
+ 1 file changed, 18 insertions(+), 14 deletions(-)
+
+diff --git a/networking/httpd.c b/networking/httpd.c
+index ffc58e10b..c835ade70 100644
+--- a/networking/httpd.c
++++ b/networking/httpd.c
+@@ -41,7 +41,7 @@
+  * H:/serverroot     # define the server root. It will override -h
+  * A:172.20.         # Allow address from 172.20.0.0/16
+  * A:10.0.0.0/25     # Allow any address from 10.0.0.0-10.0.0.127
+- * A:10.0.0.0/255.255.255.128  # Allow any address that previous set
++ * A:10.0.0.0/255.255.255.128  # Same as the previous
+  * A:127.0.0.1       # Allow local loopback connections
+  * D:*               # Deny from other IP connections
+  * E404:/path/e404.html # /path/e404.html is the 404 (not found) error page
+@@ -63,7 +63,7 @@
+  * Deny/Allow IP logic:
+  *  - Default is to allow all (Allow all (A:*) is a no-op).
+  *  - Deny rules take precedence over allow rules.
+- *  - "Deny all" rule (D:*) is applied last.
++ *  - However, "Deny all" rule (D:*) is applied last.
+  *
+  * Example:
+  *   1. Allow only specified addresses
+@@ -345,8 +345,8 @@ typedef struct Htaccess {
+ /* Must have "next" as a first member */
+ typedef struct Htaccess_IP {
+ 	struct Htaccess_IP *next;
+-	unsigned ip;
+-	unsigned mask;
++	uint32_t ip;   /* host-endian */
++	uint32_t mask; /* host-endian */
+ 	int allow_deny;
+ } Htaccess_IP;
+ #endif
+@@ -592,11 +592,11 @@ static ALWAYS_INLINE void free_Htaccess_IP_list(Htaccess_IP **pptr)
+ #if ENABLE_FEATURE_HTTPD_ACL_IP
+ /* Returns presumed mask width in bits or < 0 on error.
+  * Updates strp, stores IP at provided pointer */
+-static int scan_ip(const char **strp, unsigned *ipp, unsigned char endc)
++static int scan_ip(const char **strp, uint32_t *ipp, unsigned char endc)
+ {
+ 	const char *p = *strp;
+ 	int auto_mask = 8;
+-	unsigned ip = 0;
++	uint32_t ip = 0;
+ 	int j;
+ 
+ 	if (*p == '/')
+@@ -634,10 +634,10 @@ static int scan_ip(const char **strp, unsigned *ipp, unsigned char endc)
+ }
+ 
+ /* Returns 0 on success. Stores IP and mask at provided pointers */
+-static int scan_ip_mask(const char *str, unsigned *ipp, unsigned *maskp)
++static int scan_ip_mask(const char *str, uint32_t *ipp, uint32_t *maskp)
+ {
+ 	int i;
+-	unsigned mask;
++	uint32_t mask;
+ 	char *p;
+ 
+ 	i = scan_ip(&str, ipp, '/');
+@@ -652,15 +652,16 @@ static int scan_ip_mask(const char *str, unsigned *ipp, unsigned *maskp)
+ 			/* (return 0 (success) only if it has N.N.N.N form) */
+ 			return scan_ip(&str, maskp, '\0') - 32;
+ 		}
+-		if (*p)
++		if (*p) /* 'xxx' had something apart from just digits */
+ 			return -1;
+ 	}
++	//else: i = "automask" (the count of explicit IP components: "10.0[.]" = 16)
+ 
+ 	if (i > 32)
+ 		return -1;
+ 
+-	if (sizeof(unsigned) == 4 && i == 32) {
+-		/* mask >>= 32 below may not work */
++	if (i == 32) {
++		/* mask >>= 32 below may not work (according to C standard) */
+ 		mask = 0;
+ 	} else {
+ 		mask = 0xffffffff;
+@@ -828,15 +829,18 @@ static int parse_conf(const char *path, int flag)
+ 			if (scan_ip_mask(after_colon, &pip->ip, &pip->mask)) {
+ 				/* IP{/mask} syntax error detected, protect all */
+ 				ch = 'D';
++				//bb_error_msg("ERR");
++				pip->ip = 0; /* could be set before error is detected - zero it (again) */
+ 				pip->mask = 0;
+ 			}
++			//bb_error_msg_and_die("ip:0x%08x mask:0x%08x", pip->ip, pip->mask);
+ 			pip->allow_deny = ch;
+ 			if (ch == 'D') {
+ 				/* Deny:from_IP - prepend */
+ 				pip->next = G.ip_a_d;
+ 				G.ip_a_d = pip;
+ 			} else {
+-				/* A:from_IP - append (thus all D's precedes A's) */
++				/* A:from_IP - append (thus all D's precede A's) */
+ 				Htaccess_IP *prev_IP = G.ip_a_d;
+ 				if (prev_IP == NULL) {
+ 					G.ip_a_d = pip;
+@@ -1921,7 +1925,7 @@ static NOINLINE void send_file_and_exit(const char *url, int what)
+ }
+ 
+ #if ENABLE_FEATURE_HTTPD_ACL_IP
+-static void if_ip_denied_send_HTTP_FORBIDDEN_and_exit(unsigned remote_ip)
++static void if_ip_denied_send_HTTP_FORBIDDEN_and_exit(uint32_t remote_ip)
+ {
+ 	Htaccess_IP *cur;
+ 
+@@ -2184,7 +2188,7 @@ static void handle_incoming_and_exit(const len_and_sockaddr *fromAddr)
+ 	char *urlp;
+ 	char *tptr;
+ #if ENABLE_FEATURE_HTTPD_ACL_IP
+-	unsigned remote_ip;
++	uint32_t remote_ip;
+ #endif
+ #if ENABLE_FEATURE_HTTPD_CGI
+ 	unsigned total_headers_len;
diff --git a/meta/recipes-core/busybox/busybox_1.36.1.bb b/meta/recipes-core/busybox/busybox_1.36.1.bb
index 024ef12288..dba8489eb9 100644
--- a/meta/recipes-core/busybox/busybox_1.36.1.bb
+++ b/meta/recipes-core/busybox/busybox_1.36.1.bb
@@ -71,6 +71,7 @@ SRC_URI = "https://busybox.net/downloads/busybox-${PV}.tar.bz2;name=tarball \
            file://CVE-2026-88830.patch \
            file://CVE-2026-88832.patch \
            file://CVE-2026-88839.patch \
+           file://CVE-2026-88831.patch \
            "
 SRC_URI:append:libc-musl = " file://musl.cfg "
 # TODO http://lists.busybox.net/pipermail/busybox/2023-January/090078.html

-- 
2.43.0

