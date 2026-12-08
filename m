From: Pavee Zheng <pavee.zheng@gmail.com>
Date: Tue, 08 Dec 2026 16:42:06 +0800
Subject: [PATCH] get_maintainer: avoid double-encoding UTF-8 in --json
 output
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 8bit
Message-Id: <20261208-patch-get-maintainer-json-utf8-v1-1-5911b1310956@gmail.com>
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/yWOQQ6DMAwEv4J8rlWIKEX9SsUhCYYElYDs0FZC/
 L0JPfgwq9WsdxBiTwKPYgemtxe/hATVpQDrdBgJfZ8YVKmaSpUtrjpahyNFnLUPMR0xTrIE3OL
 QYl2bm21VY+49QZKsTIP/ngPP7s+ymYlszNbcMFoIDetgXY7yE/Q55a/kvs5aIjEcxw9QBVAAq
 wAAAA==
X-Change-ID: 20261208-patch-get-maintainer-json-utf8-44b5c826b7de
To: Joe Perches <joe@perches.com>, 
 Andrew Morton <akpm@linux-foundation.org>
Cc: Sasha Levin <sashal@kernel.org>, linux-kernel@vger.kernel.org, 
 stable@vger.kernel.org, Pavee Zheng <pavee.zheng@gmail.com>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796719329; l=2927;
 i=pavee.zheng@gmail.com; s=20261203; h=from:subject:message-id;
 bh=cD+UwdMNKiddt0uY+qeHZx2OSyY+O3N5fSodD9Vj/9g=;
 b=PpEaAyPEjv+EaCOi/+3NNOL7cMRyE66GmLHu1Z412VzaAGklDH/bA2ZiHgAUZUJJGK3zh5IZp
 az352/2Is9hAQRGVFu+zstBYGi/frhHnXwWxM23UjJmvslY6xW1L1Tj
X-Developer-Key: i=pavee.zheng@gmail.com; a=ed25519;
 pk=tKWX/JHvHgKJscWsVefc3+t39eSysVDI8/ZkQl1Rlyo=
X-Endpoint-Received: by B4 Relay for pavee.zheng@gmail.com/20261203 with auth_id=1729
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

scripts/get_maintainer.pl enables the :encoding(UTF-8) PerlIO layer on
STDOUT via "use open qw(:std :encoding(UTF-8));". When --json is used,
JSON::PP->new->canonical->utf8 encodes Perl character strings into raw
UTF-8 byte sequences, and print() then encodes those bytes as UTF-8 a
second time.

As a result, non-ASCII names from MAINTAINERS and git history are
corrupted into mojibake in --json output; for example, the U+00DF ("ß")
in "Thomas Weißschuh" is encoded as U+00C3 U+009F (0xc3 0x83 0xc2 0x9f).

Drop ->utf8 from the JSON::PP encoder so encode() returns a Perl
character string and STDOUT performs UTF-8 encoding once.

Fixes: 09d8b39563e8 ("get_maintainer: add --json output mode")
Cc: stable@vger.kernel.org
Signed-off-by: Pavee Zheng <pavee.zheng@gmail.com>
---
Found and prepared with the assistance of an AI coding assistant.

Based on v7.4-rc5 (fe6ff8d5d675); also verified to apply cleanly to
linux-next (next-20261202).

Verification (Linux container: Debian 12 aarch64, Perl 5.36.0,
JSON::PP 4.07, LC_ALL=C.UTF-8; and local macOS Perl 5.34.1):
- perl -cw scripts/get_maintainer.pl: syntax OK, 0 warnings.
- --no-git --json -f tools/include/nolibc/nolibc.h: emits valid UTF-8
  JSON with "Thomas Weißschuh" (U+00DF, validated with python3 -m
  json.tool and json.loads(); previously double-encoded as U+00C3
  U+009F).
- Verified 39 diverse non-ASCII MAINTAINERS entries (27 unique
  non-ASCII characters across Latin-1 Supplement and Latin Extended):
  39/39 were corrupted before the fix and 39/39 match plain-text UTF-8
  output verbatim after the fix with 0 stderr warnings.
- --git --no-m --no-r --no-l --git-since=2-years-ago --json on
  tools/include/nolibc/nolibc.h ("Thomas Weißschuh") and
  drivers/hwmon/k10temp.c ("René Rebe"): valid UTF-8 JSON.
- Verified TTY (PTY) vs piped stdout (default and with --scm --status
  --subsystem --web --bug): byte-for-byte identical JSON output with
  unchanged keys.

Scope limitations:
- Tested with Perl 5.36.0 (Linux) and Perl 5.34.1 (macOS) under UTF-8
  locales; non-UTF-8 locales and older Perl versions were not tested.
---
 scripts/get_maintainer.pl | 2 +-
 1 file changed, 1 insertion(+), 1 deletion(-)

diff --git a/scripts/get_maintainer.pl b/scripts/get_maintainer.pl
index 265245e568c6..7ac70698aa05 100755
--- a/scripts/get_maintainer.pl
+++ b/scripts/get_maintainer.pl
@@ -685,7 +685,7 @@ if ($json) {
     $result{web} = \@web if ($web);
     $result{bug} = \@bug if ($bug);
 
-    my $json_encoder = JSON::PP->new->canonical->utf8;
+    my $json_encoder = JSON::PP->new->canonical;
     print($json_encoder->encode(\%result) . "\n");
 } else {
     output(@maintainers) if (@maintainers);

---
base-commit: fe6ff8d5d675c01793b9f051d16055dd4aa75244
change-id: 20261208-patch-get-maintainer-json-utf8-44b5c826b7de

Best regards,
--  
Pavee Zheng <pavee.zheng@gmail.com>

