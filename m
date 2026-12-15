From: Daniel Turull <daniel.turull@ericsson.com>
Date: Tue, 15 Dec 2026 12:27:39 +0000
Subject: [scarthgap][PATCH] wget: fix CVE-2026-16599
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 8bit
Message-Id: <20261215-wget-cves-v1-1-cca712a2823a@ericsson.com>
X-B4-Tracking: v=1; b=H4sIADoyIWsC/yXMQQqDMBBA0avIrBtIpjRIryIu4mSM48JKJlVBv
 HvTdvng809QzsIKz+aEzJuovJYKd2uAprAkNhKrAS16h7Y1e+JiaGM1ZH1Ed8f48CPUfs08yvF
 7df3f+h5mpvIddEohlymFtYfr+gAKELpJeAAAAA==
X-Change-ID: 20261208-wget-cves-c06d2132d56f
To: openembedded-core@lists.openembedded.org
Cc: Daniel Turull <daniel.turull@ericsson.com>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797337665; l=4014;
 i=daniel.turull@ericsson.com; s=20261019; h=from:subject:message-id;
 bh=phNvV5sAey5CRID50s0DNSmhKL9GFUXQcX4LeD5kHI8=;
 b=m3406VkdH0btdq7arSqHCOvk2WVV0VOT9Z2eMKrm1tYaYFooIEbWE73/XKuGfpcv0j81xRv0+
 smSf1C54kXUD0L8d+Ci410nAIfV3yy8Omqpq4OxfS0k3mdNTMQjCtgz
X-Developer-Key: i=daniel.turull@ericsson.com; a=ed25519;
 pk=1QF/qsfvjFl7t7iTI/kFZLai0GKLGnc1IqJ5WJopBbY=
X-Endpoint-Received: by B4 Relay for daniel.turull@ericsson.com/20261019 with auth_id=1240
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Backport patch to fix CVE-2026-16599.

References:
  https://nvd.nist.gov/vuln/detail/CVE-2026-16599
  https://osv.dev/list?q=CVE-2026-16599

Upstream fix:
  https://gitlab.com/gnuwget/wget/commit/e9697d98e7249b0f68a6be040a4f3dcc5bc101fa [osv]

Signed-off-by: Daniel Turull <daniel.turull@ericsson.com>
---
Backport CVE fixes for wget to scarthgap:

wget: fix CVE-2026-16599
---
 .../wget/wget/CVE-2026-16599.patch                 | 63 ++++++++++++++++++++++
 meta/recipes-extended/wget/wget_1.21.4.bb          |  1 +
 2 files changed, 64 insertions(+)

diff --git a/meta/recipes-extended/wget/wget/CVE-2026-16599.patch b/meta/recipes-extended/wget/wget/CVE-2026-16599.patch
new file mode 100644
index 0000000000..d1c0db5f4b
--- /dev/null
+++ b/meta/recipes-extended/wget/wget/CVE-2026-16599.patch
@@ -0,0 +1,63 @@
+From 2fa19d10b77ca0315f34aa92ed86b4ffa8aa8a71 Mon Sep 17 00:00:00 2001
+From: =?UTF-8?q?Tim=20R=C3=BChsen?= <tim.ruehsen@gmx.de>
+Date: Sat, 20 Jun 2026 14:39:54 +0200
+Subject: [PATCH] Fix server-controlled unbounded MD5 loop in FTP OPIE
+MIME-Version: 1.0
+Content-Type: text/plain; charset=UTF-8
+Content-Transfer-Encoding: 8bit
+
+* src/ftp-basic.c (ftp_login): Limit the skey sequence to 9999.
+
+Report:
+wget accepts an unbounded server-controlled integer as the iteration
+count for its OPIE/S-KEY MD5 key-derivation loop. No upper bound is
+enforced on the sequence number supplied by the server in the FTP
+challenge line. The value is passed directly to skey_response() as a
+loop counter, causing wget to perform up to ~2.1 billion full MD5
+computations before responding to the authentication challenge.
+
+Reported-by: Michał Majchrowicz and Marcin Wyczechowski
+
+CVE: CVE-2026-16599
+Upstream-Status: Backport [https://gitlab.com/gnuwget/wget/commit/e9697d98e7249b0f68a6be040a4f3dcc5bc101fa]
+Signed-off-by: Daniel Turull <daniel.turull@ericsson.com>
+---
+ src/ftp-basic.c | 15 +++++++++++----
+ 1 file changed, 11 insertions(+), 4 deletions(-)
+
+diff --git a/src/ftp-basic.c b/src/ftp-basic.c
+index d999027a..f648f9e7 100644
+--- a/src/ftp-basic.c
++++ b/src/ftp-basic.c
+@@ -204,12 +204,11 @@ ftp_login (int csock, const char *acc, const char *pass)
+       "331 s/key ",
+       "331 opiekey "
+     };
+-    size_t i;
+     const char *seed = NULL;
+ 
+-    for (i = 0; i < countof (skey_head); i++)
++    for (size_t i = 0; i < countof (skey_head); i++)
+       {
+-        int l = strlen (skey_head[i]);
++        size_t l = strlen (skey_head[i]);
+         if (0 == c_strncasecmp (skey_head[i], respline, l))
+           {
+             seed = respline + l;
+@@ -222,7 +221,15 @@ ftp_login (int csock, const char *acc, const char *pass)
+ 
+         /* Extract the sequence from SEED.  */
+         for (; c_isdigit (*seed); seed++)
+-          skey_sequence = 10 * skey_sequence + *seed - '0';
++          {
++            skey_sequence = 10 * skey_sequence + *seed - '0';
++            if (skey_sequence > 9999)
++              {
++                xfree (respline);
++                return FTPLOGREFUSED;
++              }
++          }
++
+         if (*seed == ' ')
+           ++seed;
+         else
diff --git a/meta/recipes-extended/wget/wget_1.21.4.bb b/meta/recipes-extended/wget/wget_1.21.4.bb
index 6ae0fc75b1..e755e04860 100644
--- a/meta/recipes-extended/wget/wget_1.21.4.bb
+++ b/meta/recipes-extended/wget/wget_1.21.4.bb
@@ -10,6 +10,7 @@ SRC_URI = "${GNU_MIRROR}/wget/wget-${PV}.tar.gz \
            file://CVE-2026-58472-regression.patch \
            file://CVE-2026-58470.patch \
            file://CVE-2026-58470-regression.patch \
+          file://CVE-2026-16599.patch \
           "
 
 SRC_URI[sha256sum] = "81542f5cefb8faacc39bbbc6c82ded80e3e4a88505ae72ea51df27525bcde04c"

---
base-commit: f8a0c99b3a8130d2ce60ecdec01f0b6c4b79b305
change-id: 20261208-wget-cves-c06d2132d56f

Best regards,
--  
Daniel Turull <daniel.turull@ericsson.com>

